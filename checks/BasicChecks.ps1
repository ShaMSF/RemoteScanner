# Basic remote checks for RemoteScanner.
# Current PowerShell CIM cmdlets are preferred (CIM over DCOM); WMI/DCOM is
# retained as a fallback for machines where the CIM session cannot be opened.
# Each check returns a hashtable describing one XML <event> result.

function New-BasicCheckEvent {
    param(
        [string]$Result,
        [string]$Verification,
        [string]$Name,
        [string]$Comment,
        [hashtable]$Variables = @{}
    )
    return @{
        Result       = $Result
        Verification = $Verification
        Name         = $Name
        Comment      = $Comment
        Variables    = $Variables
    }
}

function Test-RemoteScannerLocalComputer {
    param([string]$Computer)
    return ($Computer -ieq $env:COMPUTERNAME -or $Computer -ieq 'localhost' -or $Computer -ieq '.')
}

function Invoke-RemotePowerShellCommand {
    param(
        [string]$Computer,
        [scriptblock]$ScriptBlock,
        [object[]]$ArgumentList = @(),
        [switch]$Local
    )
    if ($Local) {
        try { return & $ScriptBlock @ArgumentList } catch { return $null }
    }
    $session = $null
    try {
        $option = New-PSSessionOption -OpenTimeout 3000 -CancelTimeout 3000 -ErrorAction Stop
        $session = New-PSSession -ComputerName $Computer -SessionOption $option -ErrorAction Stop
        return Invoke-Command -Session $session -ScriptBlock $ScriptBlock `
            -ArgumentList $ArgumentList -ErrorAction Stop
    } catch {
        return $null
    } finally {
        if ($session) { $null = Remove-PSSession -Session $session -ErrorAction SilentlyContinue }
    }
}

function Invoke-RemoteQuery {
    param(
        [string]$Computer,
        [string]$ClassName,
        [string]$Filter,
        [scriptblock]$Processor
    )
    $result = $null
    $session = $null
    try {
        $option = New-CimSessionOption -Protocol DCOM -ErrorAction Stop
        $session = New-CimSession -ComputerName $Computer -SessionOption $option -ErrorAction Stop
        $params = @{
            CimSession   = $session
            ClassName    = $ClassName
            ErrorAction  = 'Stop'
        }
        if ($Filter) { $params.Filter = $Filter }
        $items = @(Get-CimInstance @params)
        if ($Processor) { $result = & $Processor $items } else { $result = $items }
    } catch {
        $result = $null
    } finally {
        if ($session) { $null = Remove-CimSession -CimSession $session -ErrorAction SilentlyContinue }
    }

    # Fallback for systems where CIM/DCOM is unavailable.
    if ($null -eq $result) {
        try {
            $params = @{
                Class       = $ClassName
                ComputerName = $Computer
                ErrorAction = 'Stop'
            }
            if ($Filter) { $params.Filter = $Filter }
            $items = @(Get-WmiObject @params)
            if ($Processor) { $result = & $Processor $items } else { $result = $items }
        } catch {
            $result = $null
        }
    }
    return $result
}

function Get-RemoteScannerIpAddresses {
    param([string]$Computer)
    $processor = {
        param($items)
        $ipv4 = @()
        $ipv6 = @()
        foreach ($item in $items) {
            foreach ($address in @($item.IPAddress)) {
                $text = [string]$address
                if ([string]::IsNullOrWhiteSpace($text)) { continue }
                if ($text -match '^\d{1,3}(\.\d{1,3}){3}') { $ipv4 += $text }
                elseif ($text.Contains(':')) { $ipv6 += ($text -replace '%.*', '') }
            }
        }
        return @{ IPv4 = $ipv4; IPv6 = $ipv6 }
    }
    $result = Invoke-RemoteQuery -Computer $Computer `
        -ClassName 'Win32_NetworkAdapterConfiguration' -Filter 'IPEnabled=True' `
        -Processor $processor
    $ipv4 = if ($result) { @($result.IPv4) } else { @() }
    $ipv6 = if ($result) { @($result.IPv6) } else { @() }

    # DNS is a useful second source, especially when adapter properties differ
    # between CIM and WMI. De-duplicate both lists before returning them.
    try {
        $addresses = [System.Net.Dns]::GetHostAddresses($Computer)
        foreach ($address in $addresses) {
            $text = [string]$address.IPAddressToString
            if ($address.AddressFamily -eq [Net.Sockets.AddressFamily]::InterNetwork) {
                $ipv4 += $text
            } elseif ($address.AddressFamily -eq [Net.Sockets.AddressFamily]::InterNetworkV6) {
                $ipv6 += ($text -replace '%.*', '')
            }
        }
    } catch { }
    return @{
        IPv4 = @($ipv4 | Select-Object -Unique)
        IPv6 = @($ipv6 | Select-Object -Unique)
    }
}

function Format-RemoteScannerIpComment {
    param([hashtable]$Addresses, [string]$Fallback)
    $parts = @()
    $ipv4 = if ($Addresses) { @($Addresses.IPv4) } else { @() }
    $ipv6 = if ($Addresses) { @($Addresses.IPv6) } else { @() }
    if ($ipv4.Count -gt 0) { $parts += 'IPv4: ' + ($ipv4 -join ', ') }
    if ($ipv6.Count -gt 0) { $parts += 'IPv6: ' + ($ipv6 -join ', ') }
    if ($parts.Count -gt 0) { return $parts -join '; ' }
    return $Fallback
}

function Invoke-BasicPingCheck {
    param([string]$Computer, [switch]$Fast)

    if ($Fast) {
        # Fast mode is for individual remote-check prechecks. It sends two
        # Test-Connection attempts but does not wait for the WMI fallback.
        $replies = @()
        try {
            $replies = @(Test-Connection -ComputerName $Computer -Count 2 -ErrorAction Stop)
        } catch {
            return New-BasicCheckEvent -Result 'failure' -Verification 'pingcomputer' `
                -Name 'Unreachable' -Comment 'Unreachable' `
                -Variables @{ networkstatus = 'Unreachable'; ipaddress = 'Unreachable' }
        }
        $succeeded = $false
        $lastCode = $null
        foreach ($reply in $replies) {
            if ($null -eq $reply) { continue }
            $replyCode = $null
            try { $replyCode = [int]$reply.StatusCode } catch { $replyCode = $null }
            if ($null -ne $replyCode -and $replyCode -eq 0) {
                $succeeded = $true
                break
            }
            if ($null -ne $replyCode) { $lastCode = $replyCode }
        }
        if (-not $succeeded) {
            $status = if ($lastCode -eq 11010) { 'Request Timed Out' } else { 'Unreachable' }
            return New-BasicCheckEvent -Result 'failure' -Verification 'pingcomputer' `
                -Name $status -Comment $status `
                -Variables @{ networkstatus = $status; ipaddress = $status }
        }
        # The access precheck discards this internal success event so it does
        # not add a separate summary point.
        return New-BasicCheckEvent -Result 'success' -Verification 'pingcomputer' `
            -Name 'On-line' -Comment 'Fast ping succeeded'
    }

    $code = $null
    $replyAddress = ''
    try {
        $reply = Test-Connection -ComputerName $Computer -Count 1 -ErrorAction Stop |
            Select-Object -First 1
        if ($reply) {
            $code = [int]$reply.StatusCode
            $replyAddress = [string]$reply.ReplyAddress
        }
    } catch { $code = $null }

    if ($null -ne $code) {
        if ($code -eq 0) {
            $addresses = Get-RemoteScannerIpAddresses -Computer $Computer
            $ipComment = Format-RemoteScannerIpComment -Addresses $addresses -Fallback $replyAddress
            return New-BasicCheckEvent -Result 'success' -Verification 'pingcomputer' `
                -Name 'On-line' -Comment $ipComment `
                -Variables @{ networkstatus = 'On-line'; ipaddress = $ipComment }
        }
        $status = if ($code -eq 11010) { 'Request Timed Out' } else { 'Unreachable' }
        return New-BasicCheckEvent -Result 'failure' -Verification 'pingcomputer' `
            -Name $status -Comment $status `
            -Variables @{ networkstatus = $status; ipaddress = $status }
    }

    # WMI fallback also supplies a protocol address when Test-Connection is unavailable.
    try {
        $filter = "Address='$Computer' and Timeout=3000"
        $ping = Get-WmiObject -Class Win32_PingStatus -Filter $filter -ErrorAction Stop |
            Select-Object -First 1
        if ($ping) {
            $address = [string]$ping.ProtocolAddress
            $code = $null
            $resolutionCode = $null
            if (-not [string]::IsNullOrWhiteSpace([string]$ping.StatusCode)) {
                try { $code = [int]$ping.StatusCode } catch { $code = $null }
            }
            if (-not [string]::IsNullOrWhiteSpace([string]$ping.PrimaryAddressResolutionStatus)) {
                try { $resolutionCode = [int]$ping.PrimaryAddressResolutionStatus } catch { $resolutionCode = $null }
            }
            if ($null -ne $resolutionCode -and $resolutionCode -ne 0) { $code = $resolutionCode }
            if ($null -ne $code -and $code -eq 0) {
                $addresses = Get-RemoteScannerIpAddresses -Computer $Computer
                $ipComment = Format-RemoteScannerIpComment -Addresses $addresses -Fallback $address
                return New-BasicCheckEvent -Result 'success' -Verification 'pingcomputer' `
                    -Name 'On-line' -Comment $ipComment `
                    -Variables @{ networkstatus = 'On-line'; ipaddress = $ipComment }
            }
            $status = if ($code -eq 11010 -or $resolutionCode -eq 11010) { 'Request Timed Out' } else { 'Unreachable' }
            $comment = if ($address) { $address } else { $status }
            return New-BasicCheckEvent -Result 'failure' -Verification 'pingcomputer' `
                -Name $status -Comment $comment `
                -Variables @{ networkstatus = $status; ipaddress = $comment }
        }
    } catch { }
    return New-BasicCheckEvent -Result 'failure' -Verification 'pingcomputer' `
        -Name 'Unreachable' -Comment 'Request Timed Out' `
        -Variables @{ networkstatus = 'Unreachable'; ipaddress = 'Request Timed Out' }
}

function Invoke-BasicWmiCheck {
    param([string]$Computer)
    $processor = {
        param($items)
        if ($items.Count -gt 0) { return @{ Connected = $true } }
        return $null
    }
    $result = Invoke-RemoteQuery -Computer $Computer -ClassName 'Win32_OperatingSystem' `
        -Processor $processor
    if ($result) {
        return New-BasicCheckEvent -Result 'success' -Verification 'connecttowmi' `
            -Name 'Authentication' -Comment 'Integrated authentication'
    }
    return New-BasicCheckEvent -Result 'failure' -Verification 'connecttowmi' `
        -Name 'Authentication' -Comment 'Unable to connect to CIM/WMI'
}

function Invoke-BasicLoggedOnUserCheck {
    param([string]$Computer)
    $processor = {
        param($items)
        $cs = $items | Select-Object -First 1
        if (-not $cs) { return $null }
        return @{ UserName = [string]$cs.UserName }
    }
    $result = Invoke-RemoteQuery -Computer $Computer -ClassName 'Win32_ComputerSystem' `
        -Processor $processor
    $userName = if ($result) { [string]$result.UserName } else { '' }
    if ($userName.Length -gt 0) {
        # Match scanner.vbs: event name is blank, comment and Field1 carry UserName.
        return New-BasicCheckEvent -Result 'success' -Verification 'loggedonuser' `
            -Name '' -Comment $userName -Variables @{ field1 = $userName }
    }
    return New-BasicCheckEvent -Result 'failure' -Verification 'loggedonuser' `
        -Name '' -Comment 'No logged on user' -Variables @{ field1 = '' }
}

function Convert-WmiDateToDateTime {
    param([object]$WmiDate)
    if ($WmiDate -is [DateTime]) { return $WmiDate }
    $text = [string]$WmiDate
    if ([string]::IsNullOrWhiteSpace($text)) { return $null }
    try {
        return [System.Management.ManagementDateTimeConverter]::ToDateTime($text)
    } catch { }
    try {
        return [DateTime]::Parse($text, [Globalization.CultureInfo]::CurrentCulture)
    } catch { return $null }
}

function Invoke-BasicUptimeCheck {
    param([string]$Computer)
    $processor = {
        param($items)
        $os = $items | Select-Object -First 1
        if (-not $os) { return $null }
        return @{ LastBootupTime = $os.LastBootupTime }
    }
    $result = Invoke-RemoteQuery -Computer $Computer -ClassName 'Win32_OperatingSystem' `
        -Processor $processor
    $boot = if ($result) { Convert-WmiDateToDateTime -WmiDate $result.LastBootupTime } else { $null }
    if (-not $boot) {
        return New-BasicCheckEvent -Result 'failure' -Verification 'lastbootuptime' `
            -Name '' -Comment 'Unable to retrieve' -Variables @{ field2 = ''; field3 = '' }
    }
    $lastBootText = $boot.ToString('g')
    $span = [DateTime]::Now - $boot
    if ($span.TotalSeconds -lt 0) { $span = [TimeSpan]::Zero }
    $days = [int][math]::Floor($span.TotalDays)
    $uptimeText = '{0} days, {1:00}:{2:00}:{3:00}' -f $days, $span.Hours, $span.Minutes, $span.Seconds
    return New-BasicCheckEvent -Result 'success' -Verification 'lastbootuptime' `
        -Name $lastBootText -Comment "Uptime: $uptimeText" `
        -Variables @{ field2 = $lastBootText; field3 = $uptimeText }
}

function Invoke-BasicComputerInfoCheck {
    param([string]$Computer)
    $csProcessor = {
        param($items)
        $cs = $items | Select-Object -First 1
        if (-not $cs) { return $null }
        return @{
            Name   = [string]$cs.Name
            Domain = [string]$cs.Domain
            Role   = [string]$cs.DomainRole
        }
    }
    $osProcessor = {
        param($items)
        $os = $items | Select-Object -First 1
        if (-not $os) { return $null }
        return @{
            Caption  = [string]$os.Caption
            Version  = [string]$os.Version
            Build    = [string]$os.BuildNumber
        }
    }
    $cs = Invoke-RemoteQuery -Computer $Computer -ClassName 'Win32_ComputerSystem' `
        -Processor $csProcessor
    $os = Invoke-RemoteQuery -Computer $Computer -ClassName 'Win32_OperatingSystem' `
        -Processor $osProcessor
    $csName = if ($cs) { [string]$cs.Name } else { '' }
    $osCaption = if ($os) { [string]$os.Caption } else { '' }
    $osVersion = if ($os) { [string]$os.Version } else { '' }
    $osBuild = if ($os) { [string]$os.Build } else { '' }
    if ([string]::IsNullOrWhiteSpace($csName) -or [string]::IsNullOrWhiteSpace($osCaption)) {
        return New-BasicCheckEvent -Result 'failure' -Verification 'computerinfo' `
            -Name $Computer -Comment 'Unable to retrieve computer/OS information' `
            -Variables @{ field2 = '' }
    }
    $comment = "$csName | $osCaption | Version $osVersion Build $osBuild"
    return New-BasicCheckEvent -Result 'success' -Verification 'computerinfo' `
        -Name $csName -Comment $comment -Variables @{ field2 = $comment }
}

function Invoke-BasicGetComputerNameCheck {
    param([string]$Computer)
    $processor = {
        param($items)
        $cs = $items | Select-Object -First 1
        if (-not $cs) { return $null }
        $caption = [string]$cs.Caption
        if ([string]::IsNullOrWhiteSpace($caption)) { $caption = [string]$cs.Name }
        if ([string]::IsNullOrWhiteSpace($caption)) { return $null }
        return @{ Caption = $caption }
    }
    $result = Invoke-RemoteQuery -Computer $Computer -ClassName 'Win32_ComputerSystem' -Processor $processor
    $caption = if ($result) { [string]$result.Caption } else { '' }
    if (-not [string]::IsNullOrWhiteSpace($caption)) {
        return New-BasicCheckEvent -Result 'success' -Verification 'getcomputername' `
            -Name $caption -Comment $caption -Variables @{ field2 = $caption }
    }
    return New-BasicCheckEvent -Result 'failure' -Verification 'getcomputername' `
        -Name '' -Comment 'Unable to retrieve'
}

function Invoke-BasicDomainRoleCheck {
    param([string]$Computer)
    $processor = {
        param($items)
        $cs = $items | Select-Object -First 1
        if (-not $cs) { return $null }
        return @{ DomainRole = [string]$cs.DomainRole }
    }
    $result = Invoke-RemoteQuery -Computer $Computer -ClassName 'Win32_ComputerSystem' -Processor $processor
    $roleCode = if ($result) { ([string]$result.DomainRole).Trim() } else { '' }
    $roles = @{
        '0' = 'Standalone Workstation'
        '1' = 'Member Workstation'
        '2' = 'Standalone Server'
        '3' = 'Member Server'
        '4' = 'Backup Domain Controller'
        '5' = 'Primary Domain Controller'
    }
    if ($roles.ContainsKey($roleCode)) {
        $role = $roles[$roleCode]
        return New-BasicCheckEvent -Result 'success' -Verification 'domainrole' `
            -Name $roleCode -Comment $role -Variables @{ field2 = $role }
    }
    return New-BasicCheckEvent -Result 'failure' -Verification 'domainrole' `
        -Name '' -Comment 'Unable to retrieve'
}

function Invoke-BasicVerifyDnsToComputerNameCheck {
    param([string]$Computer)
    $processor = {
        param($items)
        $cs = $items | Select-Object -First 1
        if (-not $cs) { return $null }
        return @{ Name = [string]$cs.Name }
    }
    $result = Invoke-RemoteQuery -Computer $Computer -ClassName 'Win32_ComputerSystem' -Processor $processor
    $localComputerName = if ($result) { [string]$result.Name } else { '' }
    if (-not [string]::IsNullOrWhiteSpace($localComputerName) -and $localComputerName -ieq $Computer) {
        return New-BasicCheckEvent -Result 'success' -Verification 'verifydnstocomputername' `
            -Name $localComputerName -Comment ''
    }
    return New-BasicCheckEvent -Result 'failure' -Verification 'verifydnstocomputername' `
        -Name "$localComputerName != $Computer" -Comment 'DNS Error'
}

function Invoke-BasicDiskCheck {
    param([string]$Computer)
    $processor = {
        param($items)
        if ($items.Count -eq 0) { return $null }
        $notes = @()
        $freeMb = 0
        $sizeMb = 0
        foreach ($disk in $items) {
            $drive = [string]$disk.DeviceID
            $freeText = [string]$disk.FreeSpace
            $sizeText = [string]$disk.Size
            if ([string]::IsNullOrWhiteSpace($freeText) -or [string]::IsNullOrWhiteSpace($sizeText)) { continue }
            try {
                $freeBytes = [double]$freeText
                $sizeBytes = [double]$sizeText
            } catch { continue }
            $free = [math]::Round($freeBytes / 1000000)
            $size = [math]::Round($sizeBytes / 1000000)
            $freeMb = $free
            $sizeMb = $size
            $notes += "$drive Free=${free} MB Size=${size} MB"
        }
        if ($notes.Count -eq 0) { return $null }
        return @{ Notes = $notes; FreeMb = $freeMb; SizeMb = $sizeMb }
    }
    $result = Invoke-RemoteQuery -Computer $Computer -ClassName 'Win32_LogicalDisk' `
        -Filter 'DriveType=3' -Processor $processor
    if (-not $result) {
        return New-BasicCheckEvent -Result 'failure' -Verification 'drivesize' `
            -Name '' -Comment 'No fixed disks found' -Variables @{ field1 = ''; field2 = '' }
    }
    $comment = (@($result.Notes) -join '; ')
    return New-BasicCheckEvent -Result 'success' -Verification 'drivesize' `
        -Name 'Disk report' -Comment $comment `
        -Variables @{ field1 = [string]$result.FreeMb; field2 = [string]$result.SizeMb }
}

function Invoke-BasicFileExistsCheck {
    param(
        [string]$Computer,
        [string]$Path,
        [string]$CheckType = 'fileexists'
    )
    if ([string]::IsNullOrWhiteSpace($Path)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $CheckType `
            -Name $Path -Comment 'Missing path parameter'
    }

    $isFolder = $CheckType -match 'folder'
    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($Path, $Folder)
        if ($Folder) {
            return [int](Test-Path -LiteralPath $Path -PathType Container)
        }
        return [int](Test-Path -LiteralPath $Path -PathType Leaf)
    } -ArgumentList @($Path, [bool]$isFolder)

    if ($null -ne $nativeResult) {
        $exists = ([int]$nativeResult -eq 1)
    } else {
        # WQL requires backslashes in path literals to be escaped.
        $escapedPath = $Path.Replace('\', '\\').Replace("'", "\'")
        $filter = "Name='$escapedPath'"
        $className = if ($isFolder) { 'Win32_Directory' } else { 'CIM_DataFile' }
        $processor = { param($items) return (@($items).Count -gt 0) }
        $exists = Invoke-RemoteQuery -Computer $Computer -ClassName $className `
            -Filter $filter -Processor $processor
    }

    if ($exists) {
        return New-BasicCheckEvent -Result 'success' -Verification $CheckType `
            -Name $Path -Comment 'Exists'
    }
    return New-BasicCheckEvent -Result 'failure' -Verification $CheckType `
        -Name $Path -Comment 'Does not exist or could not be queried'
}

. (Join-Path $PSScriptRoot 'RegistryChecks.ps1')
. (Join-Path $PSScriptRoot 'ProcessChecks.ps1')
. (Join-Path $PSScriptRoot 'ServiceChecks.ps1')
. (Join-Path $PSScriptRoot 'PsExecChecks.ps1')
. (Join-Path $PSScriptRoot 'EnvironmentChecks.ps1')
. (Join-Path $PSScriptRoot 'FileOperationChecks.ps1')
. (Join-Path $PSScriptRoot 'SecurityChecks.ps1')
. (Join-Path $PSScriptRoot 'FileContentChecks.ps1')
. (Join-Path $PSScriptRoot 'CommandChecks.ps1')
. (Join-Path $PSScriptRoot 'XmlQueryChecks.ps1')
. (Join-Path $PSScriptRoot 'RegistryKeyChecks.ps1')
. (Join-Path $PSScriptRoot 'ReusableChecks.ps1')
. (Join-Path $PSScriptRoot 'FlowChecks.ps1')

function Invoke-BasicFileVersionCheck {
    param([string]$Computer, [string]$Path, [string]$ExpectedVersion)
    $verification = 'fileversion'
    if ([string]::IsNullOrWhiteSpace($Path)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name $Path -Comment 'Missing file path parameter'
    }

    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($Path)
        if (-not (Test-Path -LiteralPath $Path -PathType Leaf -ErrorAction SilentlyContinue)) { return 'NOTFOUND' }
        try {
            $info = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($Path)
            $version = [string]$info.FileVersion
            if ([string]::IsNullOrWhiteSpace($version)) { $version = [string]$info.ProductVersion }
            return $version
        } catch { return $null }
    } -ArgumentList @($Path)

    $actual = $null
    if ($nativeResult -and $nativeResult -ne 'NOTFOUND') { $actual = [string]$nativeResult }
    if ($null -eq $actual) {
        $escapedPath = $Path.Replace('\', '\\').Replace("'", "\'")
        $filter = "Name='$escapedPath'"
        $processor = {
            param($items)
            if (@($items).Count -eq 0) { return 'NOTFOUND' }
            $item = @($items)[0]
            $version = [string]$item.Version
            if ([string]::IsNullOrWhiteSpace($version)) { $version = [string]$item.ProductVersion }
            return $version
        }
        $actual = Invoke-RemoteQuery -Computer $Computer -ClassName CIM_DataFile `
            -Filter $filter -Processor $processor
    }
    if ($null -eq $actual -or $actual -eq 'NOTFOUND' -or [string]::IsNullOrWhiteSpace($actual)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name $Path -Comment 'File does not exist or version could not be read'
    }

    $variables = @{ field1 = $actual }
    if ($ExpectedVersion -and $actual.ToUpperInvariant() -ne $ExpectedVersion.ToUpperInvariant()) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name $Path -Comment "Expecting: $ExpectedVersion Actual: $actual" -Variables $variables
    }
    return New-BasicCheckEvent -Result 'success' -Verification $verification `
        -Name $Path -Comment "Version: $actual" -Variables $variables
}

function Resolve-RemoteScannerRegistryParameters {
    param([hashtable]$Parameters)
    $keyPath = $Parameters['keypath']
    if (-not $keyPath -and $Parameters.ContainsKey('path')) { $keyPath = $Parameters['path'] }
    if (-not $keyPath -and $Parameters.ContainsKey('key')) { $keyPath = $Parameters['key'] }
    $valueName = $Parameters['valuename']
    if (-not $valueName -and $keyPath -and $Parameters.ContainsKey('value')) { $valueName = $Parameters['value'] }
    $fullPath = $Parameters['name']
    if ($fullPath -and $fullPath -match '^(.*)\\([^\\]+)$') {
        if (-not $keyPath) { $keyPath = $Matches[1] }
        if (-not $valueName) { $valueName = $Matches[2] }
    }
    return @{ KeyPath = $keyPath; ValueName = $valueName }
}

function Invoke-RemoteScannerCheck {
    param(
        [Parameter(Mandatory = $true)][string]$Computer,
        [Parameter(Mandatory = $true)][string]$Type,
        [hashtable]$Parameters = @{}
    )
    switch ($Type.ToLowerInvariant()) {
        'ping'         { return Invoke-BasicPingCheck -Computer $Computer }
        'pingcomputer' { return Invoke-BasicPingCheck -Computer $Computer }
        'wmi'          { return Invoke-BasicWmiCheck -Computer $Computer }
        'connecttowmi' { return Invoke-BasicWmiCheck -Computer $Computer }
        'loggedonuser' { return Invoke-BasicLoggedOnUserCheck -Computer $Computer }
        'uptime'       { return Invoke-BasicUptimeCheck -Computer $Computer }
        'lastbootuptime' { return Invoke-BasicUptimeCheck -Computer $Computer }
        'computerinfo' { return Invoke-BasicComputerInfoCheck -Computer $Computer }
        'getcomputername' { return Invoke-BasicGetComputerNameCheck -Computer $Computer }
        'domainrole' { return Invoke-BasicDomainRoleCheck -Computer $Computer }
        'verifydnstocomputername' { return Invoke-BasicVerifyDnsToComputerNameCheck -Computer $Computer }
        'timezonecorrect' {
            $name = [string]$Parameters['computername']
            if (-not $name) { $name = $Computer }
            return Invoke-BasicTimeZoneCorrectCheck -Computer $Computer -ComputerName $name `
                -TimeZoneOffset ([string]$Parameters['timezoneoffset'])
        }
        'desktopiconexists' {
            return Invoke-BasicDesktopIconExistsCheck -Computer $Computer `
                -Filename ([string]$Parameters['filename']) -DesktopPath ([string]$Parameters['desktoppath'])
        }
        'failedsystemapplications' {
            return Invoke-BasicFailedSystemApplicationsCheck -Computer $Computer `
                -RegistryPath ([string]$Parameters['registrypath'])
        }
        'win32_ntlogevent' {
            return Invoke-BasicWin32NtLogEventCheck -Computer $Computer `
                -EventCode ([string]$Parameters['eventcode']) -DaysAgo ([string]$Parameters['daysago'])
        }
        'wmiobjectsdatahealth' {
            $path = $Parameters['path']
            return Invoke-BasicWmiObjectsDataHealthCheck -Computer $Computer -Path $path
        }
        'ipsubnet' {
            $address = $Parameters['ipaddress']
            if (-not $address -and $Parameters.ContainsKey('address')) { $address = $Parameters['address'] }
            if (-not $address -and $Parameters.ContainsKey('ip')) { $address = $Parameters['ip'] }
            return Invoke-BasicIpSubnetCheck -Computer $Computer -Address $address
        }
        'getdnsserversearchorder' {
            $query = $Parameters['query']
            if (-not $query -and $Parameters.ContainsKey('filter')) { $query = $Parameters['filter'] }
            return Invoke-BasicGetDnsServerSearchOrderCheck -Computer $Computer -Query $query
        }
        'dhcpsettings' {
            $query = $Parameters['query']
            if (-not $query -and $Parameters.ContainsKey('filter')) { $query = $Parameters['filter'] }
            return Invoke-BasicDhcpSettingsCheck -Computer $Computer -Query $query
        }
        'macaddress' {
            $query = $Parameters['query']
            if (-not $query -and $Parameters.ContainsKey('filter')) { $query = $Parameters['filter'] }
            return Invoke-BasicMacAddressCheck -Computer $Computer -Query $query
        }
        'disks'        { return Invoke-BasicDiskCheck -Computer $Computer }
        'fileexists'   { return Invoke-BasicFileExistsCheck -Computer $Computer -Path $Parameters['path'] -CheckType $Type }
        'folderexists' { return Invoke-BasicFileExistsCheck -Computer $Computer -Path $Parameters['path'] -CheckType $Type }
        'remotefileexists'   { return Invoke-BasicFileExistsCheck -Computer $Computer -Path $Parameters['path'] -CheckType $Type }
        'remotefolderexists' { return Invoke-BasicFileExistsCheck -Computer $Computer -Path $Parameters['path'] -CheckType $Type }
        'psexec' {
            $command = $Parameters['command']
            if (-not $command -and $Parameters.ContainsKey('cmd')) { $command = $Parameters['cmd'] }
            $arguments = $Parameters['arguments']
            if (-not $arguments -and $Parameters.ContainsKey('args')) { $arguments = $Parameters['args'] }
            $timeout = $Parameters['timeout']
            if (-not $timeout) { $timeout = 30 }
            return Invoke-BasicPsExecCheck -Computer $Computer -Command $command `
                -Arguments $arguments -TimeoutSeconds $timeout
        }
        'servicestart' {
            $serviceName = $Parameters['service']
            if (-not $serviceName -and $Parameters.ContainsKey('name')) { $serviceName = $Parameters['name'] }
            return Invoke-BasicServiceActionCheck -Computer $Computer -ServiceName $serviceName -Action 'start'
        }
        'servicestop' {
            $serviceName = $Parameters['service']
            if (-not $serviceName -and $Parameters.ContainsKey('name')) { $serviceName = $Parameters['name'] }
            return Invoke-BasicServiceActionCheck -Computer $Computer -ServiceName $serviceName -Action 'stop'
        }
        'servicesetstartmode' {
            $serviceName = $Parameters['service']
            if (-not $serviceName -and $Parameters.ContainsKey('name')) { $serviceName = $Parameters['name'] }
            $startMode = $Parameters['startmode']
            if (-not $startMode -and $Parameters.ContainsKey('expectedstartmode')) { $startMode = $Parameters['expectedstartmode'] }
            return Invoke-BasicServiceActionCheck -Computer $Computer -ServiceName $serviceName `
                -Action 'setstartmode' -StartMode $startMode
        }
        'servicestate' {
            $serviceName = $Parameters['service']
            if (-not $serviceName -and $Parameters.ContainsKey('servicename')) { $serviceName = $Parameters['servicename'] }
            if (-not $serviceName -and $Parameters.ContainsKey('name')) { $serviceName = $Parameters['name'] }
            $expectedState = $Parameters['state']
            if (-not $expectedState -and $Parameters.ContainsKey('expectedstate')) { $expectedState = $Parameters['expectedstate'] }
            return Invoke-BasicServiceCheck -Computer $Computer -ServiceName $serviceName `
                -ExpectedState $expectedState -CheckType $Type
        }
        'servicestartmode' {
            $serviceName = $Parameters['service']
            if (-not $serviceName -and $Parameters.ContainsKey('servicename')) { $serviceName = $Parameters['servicename'] }
            if (-not $serviceName -and $Parameters.ContainsKey('name')) { $serviceName = $Parameters['name'] }
            $expectedStartMode = $Parameters['startmode']
            if (-not $expectedStartMode -and $Parameters.ContainsKey('expectedstartmode')) { $expectedStartMode = $Parameters['expectedstartmode'] }
            return Invoke-BasicServiceCheck -Computer $Computer -ServiceName $serviceName `
                -ExpectedStartMode $expectedStartMode -CheckType $Type
        }
        'servicestartmodeerror' {
            $serviceName = $Parameters['service']
            if (-not $serviceName -and $Parameters.ContainsKey('servicename')) { $serviceName = $Parameters['servicename'] }
            if (-not $serviceName -and $Parameters.ContainsKey('name')) { $serviceName = $Parameters['name'] }
            $expectedStartMode = $Parameters['startmode']
            if (-not $expectedStartMode -and $Parameters.ContainsKey('expectedstartmode')) { $expectedStartMode = $Parameters['expectedstartmode'] }
            return Invoke-BasicServiceCheck -Computer $Computer -ServiceName $serviceName `
                -ExpectedStartMode $expectedStartMode -CheckType $Type
        }
        'createprocess' {
            $processName = $Parameters['name']
            if (-not $processName -and $Parameters.ContainsKey('command')) { $processName = $Parameters['command'] }
            if (-not $processName -and $Parameters.ContainsKey('process')) { $processName = $Parameters['process'] }
            return Invoke-BasicCreateProcessCheck -Computer $Computer -Name $processName
        }
        'processkill' {
            $processName = $Parameters['process']
            if (-not $processName -and $Parameters.ContainsKey('name')) { $processName = $Parameters['name'] }
            $processId = 0
            if ($Parameters['processid']) { $processId = [int]$Parameters['processid'] }
            return Invoke-BasicProcessKillCheck -Computer $Computer -ProcessName $processName -ProcessId $processId
        }
        'processrunning' {
            $processName = $Parameters['process']
            if (-not $processName -and $Parameters.ContainsKey('processname')) { $processName = $Parameters['processname'] }
            return Invoke-BasicProcessCheck -Computer $Computer -ProcessName $processName
        }
        'processrunningerror' {
            $processName = $Parameters['process']
            if (-not $processName -and $Parameters.ContainsKey('processname')) { $processName = $Parameters['processname'] }
            return Invoke-BasicProcessCheck -Computer $Computer -ProcessName $processName -Invert
        }
        'registrykeyvalueset' {
            $resolved = Resolve-RemoteScannerRegistryParameters -Parameters $Parameters
            $value = $Parameters['keyvalue']
            if (-not $value -and $Parameters.ContainsKey('value')) { $value = $Parameters['value'] }
            if (-not $value -and $Parameters.ContainsKey('expected')) { $value = $Parameters['expected'] }
            $keyType = $Parameters['keytype']
            if (-not $keyType) { $keyType = 'REG_SZ' }
            return Invoke-BasicRegistrySetValueCheck -Computer $Computer -KeyPath $resolved.KeyPath `
                -ValueName $resolved.ValueName -Value $value -KeyType $keyType
        }
        'registrykeydeletevalue' {
            $resolved = Resolve-RemoteScannerRegistryParameters -Parameters $Parameters
            return Invoke-BasicRegistryDeleteValueCheck -Computer $Computer `
                -KeyPath $resolved.KeyPath -ValueName $resolved.ValueName
        }
        'registrykeyvalue' {
            $resolved = Resolve-RemoteScannerRegistryParameters -Parameters $Parameters
            $expected = $Parameters['expected']
            if (-not $expected -and $Parameters.ContainsKey('keyvalue')) { $expected = $Parameters['keyvalue'] }
            $keyType = $Parameters['keytype']
            if (-not $keyType) { $keyType = 'REG_SZ' }
            return Invoke-BasicRegistryValueCheck -Computer $Computer -KeyPath $resolved.KeyPath `
                -ValueName $resolved.ValueName -Expected $expected -KeyType $keyType
        }
        'registrykeyexists' {
            $keyPath = $Parameters['keypath']
            if (-not $keyPath -and $Parameters.ContainsKey('path')) { $keyPath = $Parameters['path'] }
            if (-not $keyPath -and $Parameters.ContainsKey('key')) { $keyPath = $Parameters['key'] }
            if (-not $keyPath -and $Parameters.ContainsKey('name')) { $keyPath = $Parameters['name'] }
            return Invoke-BasicRegistryKeyExistsCheck -Computer $Computer -KeyPath $keyPath
        }
        'registrykeyset' {
            $keyPath = $Parameters['keypath']
            if (-not $keyPath -and $Parameters.ContainsKey('path')) { $keyPath = $Parameters['path'] }
            if (-not $keyPath -and $Parameters.ContainsKey('key')) { $keyPath = $Parameters['key'] }
            $valueName = $Parameters['valuename']
            $value = $Parameters['keyvalue']
            if (-not $value -and $Parameters.ContainsKey('value')) { $value = $Parameters['value'] }
            if (-not $value -and $Parameters.ContainsKey('expected')) { $value = $Parameters['expected'] }
            $fullPath = $Parameters['name']
            if ($fullPath -and -not $keyPath) {
                if ($valueName) { $keyPath = $fullPath }
                elseif ($value) {
                    $resolved = Resolve-RemoteScannerRegistryParameters -Parameters $Parameters
                    $keyPath = $resolved.KeyPath
                    $valueName = $resolved.ValueName
                } else { $keyPath = $fullPath }
            }
            $keyType = $Parameters['keytype']
            if (-not $keyType) { $keyType = 'REG_SZ' }
            return Invoke-BasicRegistryKeySetCheck -Computer $Computer -KeyPath $keyPath `
                -ValueName $valueName -Value $value -KeyType $keyType
        }
        'registrykeydelete' {
            $keyPath = $Parameters['keypath']
            if (-not $keyPath -and $Parameters.ContainsKey('path')) { $keyPath = $Parameters['path'] }
            if (-not $keyPath -and $Parameters.ContainsKey('key')) { $keyPath = $Parameters['key'] }
            if (-not $keyPath -and $Parameters.ContainsKey('name')) { $keyPath = $Parameters['name'] }
            $includeSubkeys = ([string]$Parameters['includesubkeys'] -ieq 'true')
            return Invoke-BasicRegistryKeyDeleteCheck -Computer $Computer -KeyPath $keyPath `
                -IncludeSubkeys:$includeSubkeys
        }
        'registrykeyvalueexists' {
            $resolved = Resolve-RemoteScannerRegistryParameters -Parameters $Parameters
            return Invoke-BasicRegistryValueExistsCheck -Computer $Computer `
                -KeyPath $resolved.KeyPath -ValueName $resolved.ValueName
        }
        'registrykeyexistserror' {
            $resolved = Resolve-RemoteScannerRegistryParameters -Parameters $Parameters
            $errorIfMissing = ([string]$Parameters['errorifkeydoesnotexist'] -ieq 'true')
            return Invoke-BasicRegistryValueExistsCheck -Computer $Computer -KeyPath $resolved.KeyPath `
                -ValueName $resolved.ValueName -Invert -ErrorIfKeyDoesNotExist $errorIfMissing
        }
        'copyfile' {
            $source = $Parameters['source']
            if (-not $source -and $Parameters.ContainsKey('name')) { $source = $Parameters['name'] }
            if (-not $source -and $Parameters.ContainsKey('path')) { $source = $Parameters['path'] }
            $destination = $Parameters['destination']
            if (-not $destination -and $Parameters.ContainsKey('dest')) { $destination = $Parameters['dest'] }
            $sourceBase = $Parameters['sourcebase']
            if (-not $sourceBase -and $Parameters.ContainsKey('projectroot')) { $sourceBase = $Parameters['projectroot'] }
            return Invoke-BasicFileOperationCheck -Computer $Computer -Operation 'copyfile' `
                -Source $source -Destination $destination -SourceBase $sourceBase
        }
        'copyfolder' {
            $source = $Parameters['source']
            if (-not $source -and $Parameters.ContainsKey('name')) { $source = $Parameters['name'] }
            if (-not $source -and $Parameters.ContainsKey('path')) { $source = $Parameters['path'] }
            $destination = $Parameters['destination']
            if (-not $destination -and $Parameters.ContainsKey('dest')) { $destination = $Parameters['dest'] }
            $sourceBase = $Parameters['sourcebase']
            if (-not $sourceBase -and $Parameters.ContainsKey('projectroot')) { $sourceBase = $Parameters['projectroot'] }
            return Invoke-BasicFileOperationCheck -Computer $Computer -Operation 'copyfolder' `
                -Source $source -Destination $destination -SourceBase $sourceBase
        }
        'appendtexttolocalfile' {
            $fileName = $Parameters['filename']
            if (-not $fileName -and $Parameters.ContainsKey('name')) { $fileName = $Parameters['name'] }
            if (-not $fileName -and $Parameters.ContainsKey('path')) { $fileName = $Parameters['path'] }
            if (-not $fileName -and $Parameters.ContainsKey('file')) { $fileName = $Parameters['file'] }
            $text = $Parameters['text']
            if (-not $text -and $Parameters.ContainsKey('content')) { $text = $Parameters['content'] }
            $sourceBase = $Parameters['sourcebase']
            if (-not $sourceBase -and $Parameters.ContainsKey('projectroot')) { $sourceBase = $Parameters['projectroot'] }
            return Invoke-BasicAppendTextToLocalFileCheck -Computer $Computer -FileName $fileName `
                -Text $text -SourceBase $sourceBase
        }
        'oldfiles' {
            $path = $Parameters['name']
            if (-not $path -and $Parameters.ContainsKey('path')) { $path = $Parameters['path'] }
            if (-not $path -and $Parameters.ContainsKey('foldername')) { $path = $Parameters['foldername'] }
            $maxAge = $Parameters['maxage']
            $sourceBase = $Parameters['sourcebase']
            if (-not $sourceBase -and $Parameters.ContainsKey('projectroot')) { $sourceBase = $Parameters['projectroot'] }
            return Invoke-BasicOldFilesCheck -Computer $Computer -Path $path -MaxAge $maxAge -SourceBase $sourceBase
        }
        'deleteoldfiles' {
            $path = $Parameters['name']
            if (-not $path -and $Parameters.ContainsKey('path')) { $path = $Parameters['path'] }
            if (-not $path -and $Parameters.ContainsKey('foldername')) { $path = $Parameters['foldername'] }
            $maxAge = $Parameters['maxage']
            $sourceBase = $Parameters['sourcebase']
            if (-not $sourceBase -and $Parameters.ContainsKey('projectroot')) { $sourceBase = $Parameters['projectroot'] }
            return Invoke-BasicOldFilesCheck -Computer $Computer -Path $path -MaxAge $maxAge -SourceBase $sourceBase -Delete
        }
        'deletefile' {
            $path = $Parameters['filename']
            if (-not $path -and $Parameters.ContainsKey('name')) { $path = $Parameters['name'] }
            if (-not $path -and $Parameters.ContainsKey('path')) { $path = $Parameters['path'] }
            return Invoke-BasicFileOperationCheck -Computer $Computer -Operation 'deletefile' -Source $path
        }
        'deletefolder' {
            $path = $Parameters['foldername']
            if (-not $path -and $Parameters.ContainsKey('name')) { $path = $Parameters['name'] }
            if (-not $path -and $Parameters.ContainsKey('path')) { $path = $Parameters['path'] }
            if (-not $path -and $Parameters.ContainsKey('folder')) { $path = $Parameters['folder'] }
            return Invoke-BasicFileOperationCheck -Computer $Computer -Operation 'deletefolder' -Source $path
        }
        'createfolder' {
            $path = $Parameters['foldername']
            if (-not $path -and $Parameters.ContainsKey('name')) { $path = $Parameters['name'] }
            if (-not $path -and $Parameters.ContainsKey('path')) { $path = $Parameters['path'] }
            if (-not $path -and $Parameters.ContainsKey('folder')) { $path = $Parameters['folder'] }
            return Invoke-BasicFileOperationCheck -Computer $Computer -Operation 'createfolder' -Source $path
        }
        'environmentvariableexists' {
            $name = $Parameters['name']
            if (-not $name -and $Parameters.ContainsKey('envvar')) { $name = $Parameters['envvar'] }
            if (-not $name -and $Parameters.ContainsKey('variable')) { $name = $Parameters['variable'] }
            return Invoke-BasicEnvironmentVariableExistsCheck -Computer $Computer -Name $name
        }
        'shareexists' {
            $shareName = $Parameters['name']
            if (-not $shareName -and $Parameters.ContainsKey('share')) { $shareName = $Parameters['share'] }
            if (-not $shareName -and $Parameters.ContainsKey('sharename')) { $shareName = $Parameters['sharename'] }
            return Invoke-BasicShareExistsCheck -Computer $Computer -ShareName $shareName
        }
        'fileversion' {
            $path = $Parameters['path']
            if (-not $path -and $Parameters.ContainsKey('name')) { $path = $Parameters['name'] }
            $expected = $Parameters['version']
            if (-not $expected -and $Parameters.ContainsKey('expected')) { $expected = $Parameters['expected'] }
            return Invoke-BasicFileVersionCheck -Computer $Computer -Path $path -ExpectedVersion $expected
        }
        'fileshowstringaftermatch' {
            $fileName = $Parameters['filename']
            if (-not $fileName -and $Parameters.ContainsKey('name')) { $fileName = $Parameters['name'] }
            if (-not $fileName -and $Parameters.ContainsKey('path')) { $fileName = $Parameters['path'] }
            if (-not $fileName -and $Parameters.ContainsKey('file')) { $fileName = $Parameters['file'] }
            $searchString = $Parameters['searchstring']
            if (-not $searchString -and $Parameters.ContainsKey('search')) { $searchString = $Parameters['search'] }
            if (-not $searchString -and $Parameters.ContainsKey('expected')) { $searchString = $Parameters['expected'] }
            $sourceBase = $Parameters['sourcebase']
            if (-not $sourceBase -and $Parameters.ContainsKey('projectroot')) { $sourceBase = $Parameters['projectroot'] }
            return Invoke-BasicFileShowStringAfterMatchCheck -Computer $Computer -FileName $fileName `
                -SearchString $searchString -SourceBase $sourceBase
        }
        'filecontainsstring' {
            $fileName = $Parameters['filename']
            if (-not $fileName -and $Parameters.ContainsKey('name')) { $fileName = $Parameters['name'] }
            if (-not $fileName -and $Parameters.ContainsKey('path')) { $fileName = $Parameters['path'] }
            if (-not $fileName -and $Parameters.ContainsKey('file')) { $fileName = $Parameters['file'] }
            $searchString = $Parameters['searchstring']
            if (-not $searchString -and $Parameters.ContainsKey('search')) { $searchString = $Parameters['search'] }
            if (-not $searchString -and $Parameters.ContainsKey('expected')) { $searchString = $Parameters['expected'] }
            $lastLines = 10
            if ($Parameters['lastlines']) { $lastLines = [int]$Parameters['lastlines'] }
            $sourceBase = $Parameters['sourcebase']
            if (-not $sourceBase -and $Parameters.ContainsKey('projectroot')) { $sourceBase = $Parameters['projectroot'] }
            return Invoke-BasicFileContentCheck -Computer $Computer -Operation $Type -FileName $fileName `
                -SearchString $searchString -LastLines $lastLines -SourceBase $sourceBase
        }
        'filecontainserrorstring' {
            $fileName = $Parameters['filename']
            if (-not $fileName -and $Parameters.ContainsKey('name')) { $fileName = $Parameters['name'] }
            if (-not $fileName -and $Parameters.ContainsKey('path')) { $fileName = $Parameters['path'] }
            if (-not $fileName -and $Parameters.ContainsKey('file')) { $fileName = $Parameters['file'] }
            $searchString = $Parameters['searchstring']
            if (-not $searchString -and $Parameters.ContainsKey('search')) { $searchString = $Parameters['search'] }
            if (-not $searchString -and $Parameters.ContainsKey('expected')) { $searchString = $Parameters['expected'] }
            $lastLines = 10
            if ($Parameters['lastlines']) { $lastLines = [int]$Parameters['lastlines'] }
            $sourceBase = $Parameters['sourcebase']
            if (-not $sourceBase -and $Parameters.ContainsKey('projectroot')) { $sourceBase = $Parameters['projectroot'] }
            return Invoke-BasicFileContentCheck -Computer $Computer -Operation $Type -FileName $fileName `
                -SearchString $searchString -LastLines $lastLines -SourceBase $sourceBase
        }
        'filereadline' {
            $fileName = $Parameters['filename']
            if (-not $fileName -and $Parameters.ContainsKey('name')) { $fileName = $Parameters['name'] }
            if (-not $fileName -and $Parameters.ContainsKey('path')) { $fileName = $Parameters['path'] }
            if (-not $fileName -and $Parameters.ContainsKey('file')) { $fileName = $Parameters['file'] }
            $searchString = $Parameters['searchstring']
            if (-not $searchString -and $Parameters.ContainsKey('search')) { $searchString = $Parameters['search'] }
            if (-not $searchString -and $Parameters.ContainsKey('expected')) { $searchString = $Parameters['expected'] }
            $lastLines = 10
            if ($Parameters['lastlines']) { $lastLines = [int]$Parameters['lastlines'] }
            $sourceBase = $Parameters['sourcebase']
            if (-not $sourceBase -and $Parameters.ContainsKey('projectroot')) { $sourceBase = $Parameters['projectroot'] }
            return Invoke-BasicFileContentCheck -Computer $Computer -Operation $Type -FileName $fileName `
                -SearchString $searchString -LastLines $lastLines -SourceBase $sourceBase
        }
        'filecontainsstringinlastlines' {
            $fileName = $Parameters['filename']
            if (-not $fileName -and $Parameters.ContainsKey('name')) { $fileName = $Parameters['name'] }
            if (-not $fileName -and $Parameters.ContainsKey('path')) { $fileName = $Parameters['path'] }
            if (-not $fileName -and $Parameters.ContainsKey('file')) { $fileName = $Parameters['file'] }
            $searchString = $Parameters['searchstring']
            if (-not $searchString -and $Parameters.ContainsKey('search')) { $searchString = $Parameters['search'] }
            if (-not $searchString -and $Parameters.ContainsKey('expected')) { $searchString = $Parameters['expected'] }
            $lastLines = 10
            if ($Parameters['lastlines']) { $lastLines = [int]$Parameters['lastlines'] }
            $sourceBase = $Parameters['sourcebase']
            if (-not $sourceBase -and $Parameters.ContainsKey('projectroot')) { $sourceBase = $Parameters['projectroot'] }
            return Invoke-BasicFileContentCheck -Computer $Computer -Operation $Type -FileName $fileName `
                -SearchString $searchString -LastLines $lastLines -SourceBase $sourceBase
        }
        'filecontainsstringinlastlineserror' {
            $fileName = $Parameters['filename']
            if (-not $fileName -and $Parameters.ContainsKey('name')) { $fileName = $Parameters['name'] }
            if (-not $fileName -and $Parameters.ContainsKey('path')) { $fileName = $Parameters['path'] }
            if (-not $fileName -and $Parameters.ContainsKey('file')) { $fileName = $Parameters['file'] }
            $searchString = $Parameters['searchstring']
            if (-not $searchString -and $Parameters.ContainsKey('search')) { $searchString = $Parameters['search'] }
            if (-not $searchString -and $Parameters.ContainsKey('expected')) { $searchString = $Parameters['expected'] }
            $lastLines = 10
            if ($Parameters['lastlines']) { $lastLines = [int]$Parameters['lastlines'] }
            $sourceBase = $Parameters['sourcebase']
            if (-not $sourceBase -and $Parameters.ContainsKey('projectroot')) { $sourceBase = $Parameters['projectroot'] }
            return Invoke-BasicFileContentCheck -Computer $Computer -Operation $Type -FileName $fileName `
                -SearchString $searchString -LastLines $lastLines -SourceBase $sourceBase
        }
        'run' {
            $command = $Parameters['cmd']
            if (-not $command -and $Parameters.ContainsKey('command')) { $command = $Parameters['command'] }
            if (-not $command -and $Parameters.ContainsKey('name')) { $command = $Parameters['name'] }
            $wait = $true
            if ($Parameters.ContainsKey('wait')) {
                $waitText = [string]$Parameters['wait']
                $wait = -not ($waitText -ieq 'false' -or $waitText -eq '0')
            }
            return Invoke-BasicRunCheck -Computer $Computer -Command $command -Wait $wait
        }
        'readstdout' {
            $command = $Parameters['name']
            if (-not $command -and $Parameters.ContainsKey('cmd')) { $command = $Parameters['cmd'] }
            if (-not $command -and $Parameters.ContainsKey('command')) { $command = $Parameters['command'] }
            $searchString = $Parameters['searchstring']
            if (-not $searchString -and $Parameters.ContainsKey('search')) { $searchString = $Parameters['search'] }
            $msgSuccess = $Parameters['msgsuccess']
            if (-not $msgSuccess -and $Parameters.ContainsKey('successmessage')) { $msgSuccess = $Parameters['successmessage'] }
            $msgFailure = $Parameters['msgfailure']
            if (-not $msgFailure -and $Parameters.ContainsKey('failuremessage')) { $msgFailure = $Parameters['failuremessage'] }
            return Invoke-BasicReadStdOutCheck -Computer $Computer -Command $command `
                -SearchString $searchString -MsgSuccess $msgSuccess -MsgFailure $msgFailure
        }
        'xml_querynode' {
            $query = $Parameters['query']
            $trueAction = $Parameters['trueaction']
            if (-not $trueAction -and $Parameters.ContainsKey('true')) { $trueAction = $Parameters['true'] }
            $falseAction = $Parameters['falseaction']
            if (-not $falseAction -and $Parameters.ContainsKey('false')) { $falseAction = $Parameters['false'] }
            $xml = $Parameters['xml']
            $path = $Parameters['path']
            if (-not $path -and $Parameters.ContainsKey('xmlfile')) { $path = $Parameters['xmlfile'] }
            if (-not $path -and $Parameters.ContainsKey('filename')) { $path = $Parameters['filename'] }
            $sourceBase = $Parameters['sourcebase']
            if (-not $sourceBase -and $Parameters.ContainsKey('projectroot')) { $sourceBase = $Parameters['projectroot'] }
            return Invoke-BasicXmlQueryCheck -Computer $Computer -Query $query `
                -TrueAction $trueAction -FalseAction $falseAction -Xml $xml -Path $path -SourceBase $sourceBase
        }
        'filesize' {
            $path = $Parameters['name']
            if (-not $path -and $Parameters.ContainsKey('path')) { $path = $Parameters['path'] }
            if (-not $path -and $Parameters.ContainsKey('filename')) { $path = $Parameters['filename'] }
            if (-not $path -and $Parameters.ContainsKey('foldername')) { $path = $Parameters['foldername'] }
            $expectedSize = $Parameters['size']
            if (-not $expectedSize -and $Parameters.ContainsKey('expected')) { $expectedSize = $Parameters['expected'] }
            $sourceBase = $Parameters['sourcebase']
            if (-not $sourceBase -and $Parameters.ContainsKey('projectroot')) { $sourceBase = $Parameters['projectroot'] }
            return Invoke-BasicFileSizeCheck -Computer $Computer -Operation $Type -Path $path `
                -ExpectedSize $expectedSize -SourceBase $sourceBase
        }
        'foldersize' {
            $path = $Parameters['name']
            if (-not $path -and $Parameters.ContainsKey('path')) { $path = $Parameters['path'] }
            if (-not $path -and $Parameters.ContainsKey('filename')) { $path = $Parameters['filename'] }
            if (-not $path -and $Parameters.ContainsKey('foldername')) { $path = $Parameters['foldername'] }
            $expectedSize = $Parameters['size']
            if (-not $expectedSize -and $Parameters.ContainsKey('expected')) { $expectedSize = $Parameters['expected'] }
            $sourceBase = $Parameters['sourcebase']
            if (-not $sourceBase -and $Parameters.ContainsKey('projectroot')) { $sourceBase = $Parameters['projectroot'] }
            return Invoke-BasicFileSizeCheck -Computer $Computer -Operation $Type -Path $path `
                -ExpectedSize $expectedSize -SourceBase $sourceBase
        }
        'filedatecreated' {
            $path = $Parameters['name']
            if (-not $path -and $Parameters.ContainsKey('path')) { $path = $Parameters['path'] }
            if (-not $path -and $Parameters.ContainsKey('filename')) { $path = $Parameters['filename'] }
            $expected = $Parameters['datecreated']
            if (-not $expected -and $Parameters.ContainsKey('datemodified')) { $expected = $Parameters['datemodified'] }
            if (-not $expected -and $Parameters.ContainsKey('expected')) { $expected = $Parameters['expected'] }
            $sourceBase = $Parameters['sourcebase']
            if (-not $sourceBase -and $Parameters.ContainsKey('projectroot')) { $sourceBase = $Parameters['projectroot'] }
            return Invoke-BasicFileDateCheck -Computer $Computer -Operation $Type -Path $path `
                -Expected $expected -SourceBase $sourceBase
        }
        'filedatemodified' {
            $path = $Parameters['name']
            if (-not $path -and $Parameters.ContainsKey('path')) { $path = $Parameters['path'] }
            if (-not $path -and $Parameters.ContainsKey('filename')) { $path = $Parameters['filename'] }
            $expected = $Parameters['datecreated']
            if (-not $expected -and $Parameters.ContainsKey('datemodified')) { $expected = $Parameters['datemodified'] }
            if (-not $expected -and $Parameters.ContainsKey('expected')) { $expected = $Parameters['expected'] }
            $sourceBase = $Parameters['sourcebase']
            if (-not $sourceBase -and $Parameters.ContainsKey('projectroot')) { $sourceBase = $Parameters['projectroot'] }
            return Invoke-BasicFileDateCheck -Computer $Computer -Operation $Type -Path $path `
                -Expected $expected -SourceBase $sourceBase
        }
        'environmentvariablevalue' {
            $name = $Parameters['name']
            if (-not $name -and $Parameters.ContainsKey('envname')) { $name = $Parameters['envname'] }
            if (-not $name -and $Parameters.ContainsKey('envvar')) { $name = $Parameters['envvar'] }
            $envValue = $Parameters['envvalue']
            if (-not $envValue -and $Parameters.ContainsKey('value')) { $envValue = $Parameters['value'] }
            if (-not $envValue -and $Parameters.ContainsKey('expected')) { $envValue = $Parameters['expected'] }
            $subString = $Parameters['substring']
            if (-not $subString -and $Parameters.ContainsKey('contains')) { $subString = $Parameters['contains'] }
            if (-not $subString -and $Parameters.ContainsKey('searchstring')) { $subString = $Parameters['searchstring'] }
            return Invoke-BasicEnvironmentValueCheck -Computer $Computer -Operation $Type -Name $name `
                -EnvValue $envValue -SubString $subString
        }
        'environmentvariablevaluecontains' {
            $name = $Parameters['name']
            if (-not $name -and $Parameters.ContainsKey('envname')) { $name = $Parameters['envname'] }
            if (-not $name -and $Parameters.ContainsKey('envvar')) { $name = $Parameters['envvar'] }
            $envValue = $Parameters['envvalue']
            if (-not $envValue -and $Parameters.ContainsKey('value')) { $envValue = $Parameters['value'] }
            if (-not $envValue -and $Parameters.ContainsKey('expected')) { $envValue = $Parameters['expected'] }
            $subString = $Parameters['substring']
            if (-not $subString -and $Parameters.ContainsKey('contains')) { $subString = $Parameters['contains'] }
            if (-not $subString -and $Parameters.ContainsKey('searchstring')) { $subString = $Parameters['searchstring'] }
            return Invoke-BasicEnvironmentValueCheck -Computer $Computer -Operation $Type -Name $name `
                -EnvValue $envValue -SubString $subString
        }
        'registrykeyvalueerror' {
            $keyPath = $Parameters['name']
            if (-not $keyPath -and $Parameters.ContainsKey('keypath')) { $keyPath = $Parameters['keypath'] }
            if (-not $keyPath -and $Parameters.ContainsKey('registrykey')) { $keyPath = $Parameters['registrykey'] }
            $valueName = $Parameters['valuename']
            if (-not $valueName -and $Parameters.ContainsKey('value')) { $valueName = $Parameters['value'] }
            $keyType = $Parameters['keytype']
            $expected = $Parameters['keyvalue']
            if (-not $expected -and $Parameters.ContainsKey('expected')) { $expected = $Parameters['expected'] }
            $errorIf = $Parameters['errorifkeydoesnotexist']
            return Invoke-BasicRegistryReusableCheck -Computer $Computer -Operation $Type -KeyPath $keyPath `
                -ValueName $valueName -KeyType $keyType -Expected $expected -ErrorIfKeyDoesNotExist $errorIf
        }
        'registrykeymulticontains' {
            $keyPath = $Parameters['name']
            if (-not $keyPath -and $Parameters.ContainsKey('keypath')) { $keyPath = $Parameters['keypath'] }
            if (-not $keyPath -and $Parameters.ContainsKey('registrykey')) { $keyPath = $Parameters['registrykey'] }
            $valueName = $Parameters['valuename']
            if (-not $valueName -and $Parameters.ContainsKey('value')) { $valueName = $Parameters['value'] }
            $keyValue = $Parameters['keyvalue']
            if (-not $keyValue -and $Parameters.ContainsKey('expected')) { $keyValue = $Parameters['expected'] }
            return Invoke-BasicRegistryReusableCheck -Computer $Computer -Operation $Type -KeyPath $keyPath `
                -ValueName $valueName -KeyValue $keyValue
        }
        'scheduledtaskexists' {
            $name = $Parameters['name']
            if (-not $name -and $Parameters.ContainsKey('taskname')) { $name = $Parameters['taskname'] }
            return Invoke-BasicScheduledTaskExistsCheck -Computer $Computer -Name $name
        }
        'eventlogerrorcount' {
            $logFile = $Parameters['logfile']
            if (-not $logFile -and $Parameters.ContainsKey('log')) { $logFile = $Parameters['log'] }
            if (-not $logFile -and $Parameters.ContainsKey('name')) { $logFile = $Parameters['name'] }
            $hours = 24
            if ($Parameters['hours']) { $hours = [int]$Parameters['hours'] }
            return Invoke-BasicEventLogErrorCountCheck -Computer $Computer -LogFile $logFile -Hours $hours
        }
        'freediskspace' {
            $drive = $Parameters['driveletter']
            if (-not $drive -and $Parameters.ContainsKey('drive')) { $drive = $Parameters['drive'] }
            if (-not $drive -and $Parameters.ContainsKey('name')) { $drive = $Parameters['name'] }
            $minimum = $Parameters['minimumsize']
            if (-not $minimum -and $Parameters.ContainsKey('minimum')) { $minimum = $Parameters['minimum'] }
            return Invoke-BasicReusableDiskCheck -Computer $Computer -Operation $Type `
                -DriveLetter $drive -MinimumSize $minimum
        }
        'drivesize' {
            $drive = $Parameters['driveletter']
            if (-not $drive -and $Parameters.ContainsKey('drive')) { $drive = $Parameters['drive'] }
            if (-not $drive -and $Parameters.ContainsKey('name')) { $drive = $Parameters['name'] }
            $minimum = $Parameters['minimumsize']
            if (-not $minimum -and $Parameters.ContainsKey('minimum')) { $minimum = $Parameters['minimum'] }
            return Invoke-BasicReusableDiskCheck -Computer $Computer -Operation $Type `
                -DriveLetter $drive -MinimumSize $minimum
        }
        'logicalfilesecurity' {
            $fileName = $Parameters['filename']
            if (-not $fileName -and $Parameters.ContainsKey('name')) { $fileName = $Parameters['name'] }
            if (-not $fileName -and $Parameters.ContainsKey('path')) { $fileName = $Parameters['path'] }
            if (-not $fileName -and $Parameters.ContainsKey('file')) { $fileName = $Parameters['file'] }
            $domain = $Parameters['domain']
            $userName = $Parameters['username']
            if (-not $userName -and $Parameters.ContainsKey('user')) { $userName = $Parameters['user'] }
            $mask = $Parameters['mask']
            $sourceBase = $Parameters['sourcebase']
            if (-not $sourceBase -and $Parameters.ContainsKey('projectroot')) { $sourceBase = $Parameters['projectroot'] }
            return Invoke-BasicLogicalFileSecurityCheck -Computer $Computer -FileName $fileName `
                -Domain $domain -UserName $userName -Mask $mask -SourceBase $sourceBase
        }
        'logicalsharesecurity' {
            $shareName = $Parameters['sharename']
            if (-not $shareName -and $Parameters.ContainsKey('name')) { $shareName = $Parameters['name'] }
            if (-not $shareName -and $Parameters.ContainsKey('share')) { $shareName = $Parameters['share'] }
            $domain = $Parameters['domain']
            $userName = $Parameters['username']
            if (-not $userName -and $Parameters.ContainsKey('user')) { $userName = $Parameters['user'] }
            $mask = $Parameters['mask']
            return Invoke-BasicLogicalShareSecurityCheck -Computer $Computer -ShareName $shareName `
                -Domain $domain -UserName $userName -Mask $mask
        }
        'logicaldeviceerror' {
            return Invoke-BasicLogicalDeviceErrorCheck -Computer $Computer
        }
        'reboot' {
            $force = $false
            if ($Parameters.ContainsKey('force')) { $force = ([string]$Parameters['force'] -ieq 'true' -or [string]$Parameters['force'] -eq '1') }
            $dryRun = $false
            if ($Parameters.ContainsKey('dryrun')) { $dryRun = ([string]$Parameters['dryrun'] -ieq 'true' -or [string]$Parameters['dryrun'] -eq '1') }
            return Invoke-BasicFlowCheck -Computer $Computer -Operation $Type -Force $force -DryRun $dryRun
        }
        'shutdown' {
            $force = $false
            if ($Parameters.ContainsKey('force')) { $force = ([string]$Parameters['force'] -ieq 'true' -or [string]$Parameters['force'] -eq '1') }
            $dryRun = $false
            if ($Parameters.ContainsKey('dryrun')) { $dryRun = ([string]$Parameters['dryrun'] -ieq 'true' -or [string]$Parameters['dryrun'] -eq '1') }
            return Invoke-BasicFlowCheck -Computer $Computer -Operation $Type -Force $force -DryRun $dryRun
        }
        'sleep' {
            $time = $Parameters['time']
            return Invoke-BasicFlowCheck -Computer $Computer -Operation $Type -Time $time
        }
        'quit' {
            return Invoke-BasicFlowCheck -Computer $Computer -Operation $Type
        }
        default {
            return New-BasicCheckEvent -Result 'failure' -Verification $Type `
                -Name $Type -Comment "Unknown check type: $Type"
        }
    }
}
