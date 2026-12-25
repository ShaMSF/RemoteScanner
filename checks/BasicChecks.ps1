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

function Invoke-RemoteScannerCheck {
    param(
        [Parameter(Mandatory = $true)][string]$Computer,
        [Parameter(Mandatory = $true)][string]$Type,
        [hashtable]$Parameters = @{}
    )
    switch ($Type.ToLowerInvariant()) {
        'ping'         { return Invoke-BasicPingCheck -Computer $Computer }
        'wmi'          { return Invoke-BasicWmiCheck -Computer $Computer }
        'loggedonuser' { return Invoke-BasicLoggedOnUserCheck -Computer $Computer }
        'uptime'       { return Invoke-BasicUptimeCheck -Computer $Computer }
        'computerinfo' { return Invoke-BasicComputerInfoCheck -Computer $Computer }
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
        'servicestate' {
            $serviceName = $Parameters['service']
            if (-not $serviceName -and $Parameters.ContainsKey('servicename')) { $serviceName = $Parameters['servicename'] }
            $expectedState = $Parameters['state']
            if (-not $expectedState -and $Parameters.ContainsKey('expectedstate')) { $expectedState = $Parameters['expectedstate'] }
            return Invoke-BasicServiceCheck -Computer $Computer -ServiceName $serviceName `
                -ExpectedState $expectedState -CheckType $Type
        }
        'servicestartmode' {
            $serviceName = $Parameters['service']
            if (-not $serviceName -and $Parameters.ContainsKey('servicename')) { $serviceName = $Parameters['servicename'] }
            $expectedStartMode = $Parameters['startmode']
            if (-not $expectedStartMode -and $Parameters.ContainsKey('expectedstartmode')) { $expectedStartMode = $Parameters['expectedstartmode'] }
            return Invoke-BasicServiceCheck -Computer $Computer -ServiceName $serviceName `
                -ExpectedStartMode $expectedStartMode -CheckType $Type
        }
        'servicestartmodeerror' {
            $serviceName = $Parameters['service']
            if (-not $serviceName -and $Parameters.ContainsKey('servicename')) { $serviceName = $Parameters['servicename'] }
            $expectedStartMode = $Parameters['startmode']
            if (-not $expectedStartMode -and $Parameters.ContainsKey('expectedstartmode')) { $expectedStartMode = $Parameters['expectedstartmode'] }
            return Invoke-BasicServiceCheck -Computer $Computer -ServiceName $serviceName `
                -ExpectedStartMode $expectedStartMode -CheckType $Type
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
        'registrykeyvalue' {
            $expected = $Parameters['expected']
            if (-not $expected -and $Parameters.ContainsKey('keyvalue')) { $expected = $Parameters['keyvalue'] }
            $keyType = $Parameters['keytype']
            if (-not $keyType) { $keyType = 'REG_SZ' }
            return Invoke-BasicRegistryValueCheck -Computer $Computer `
                -KeyPath $Parameters['key'] -ValueName $Parameters['value'] `
                -Expected $expected -KeyType $keyType
        }
        default {
            return New-BasicCheckEvent -Result 'failure' -Verification $Type `
                -Name $Type -Comment "Unknown check type: $Type"
        }
    }
}
