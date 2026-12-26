function Invoke-BasicEnvironmentVariableExistsCheck {
    param([string]$Computer, [string]$Name)
    $verification = 'environmentvariableexists'
    if ([string]::IsNullOrWhiteSpace($Name)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name $Name -Comment 'Missing environment variable name'
    }
    $name = $Name.Trim()
    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($Name)
        try {
            # Match the WMI environment view first, then the current user/process view.
            foreach ($scope in @('Machine', 'User', 'Process')) {
                $value = [Environment]::GetEnvironmentVariable($Name, $scope)
                if ($null -ne $value) { return "$scope|$value" }
            }
            return 'NOTFOUND'
        } catch { return $null }
    } -ArgumentList @($name)

    if ($nativeResult -and $nativeResult -ne 'NOTFOUND') {
        $separator = $nativeResult.IndexOf('|')
        $actual = if ($separator -ge 0) { [string]$nativeResult.Substring($separator + 1) } else { [string]$nativeResult }
        return New-BasicCheckEvent -Result 'success' -Verification $verification `
            -Name $name -Comment $actual -Variables @{ environmentvariable = $actual }
    }

    $escapedName = $name.Replace("'", "''")
    $processor = {
        param($items)
        if (@($items).Count -eq 0) { return 'NOTFOUND' }
        $item = @($items)[0]
        return "CIM|$([string]$item.VariableValue)"
    }
    $actual = Invoke-RemoteQuery -Computer $Computer -ClassName Win32_Environment `
        -Filter "Name='$escapedName'" -Processor $processor
    if ($null -eq $actual -or $actual -eq 'NOTFOUND') {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name $name -Comment 'Does not exist.'
    }
    $separator = $actual.IndexOf('|')
    if ($separator -ge 0) { $actual = [string]$actual.Substring($separator + 1) }
    return New-BasicCheckEvent -Result 'success' -Verification $verification `
        -Name $name -Comment $actual -Variables @{ environmentvariable = $actual }
}

function Invoke-BasicShareExistsCheck {
    param([string]$Computer, [string]$ShareName)
    $verification = 'shareexists'
    if ([string]::IsNullOrWhiteSpace($ShareName)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name $ShareName -Comment 'Missing share name'
    }
    $shareName = $ShareName.Trim()
    $escapedName = $shareName.Replace("'", "''")
    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($Name)
        try {
            $escaped = $Name.Replace("'", "''")
            $share = Get-CimInstance Win32_Share -Filter "Name='$escaped'" -ErrorAction Stop
            if ($null -ne $share) { return 'FOUND' }
            return 'NOTFOUND'
        } catch { return $null }
    } -ArgumentList @($shareName)

    if ($nativeResult -eq 'FOUND') {
        return New-BasicCheckEvent -Result 'success' -Verification $verification `
            -Name $shareName -Comment 'Share exists'
    }
    if ($nativeResult -eq 'NOTFOUND') {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name $shareName -Comment 'The share does not exist'
    }

    $processor = {
        param($items)
        if (@($items).Count -eq 0) { return 'NOTFOUND' }
        return 'FOUND'
    }
    $result = Invoke-RemoteQuery -Computer $Computer -ClassName Win32_Share `
        -Filter "Name='$escapedName'" -Processor $processor
    if ($result -eq 'FOUND') {
        return New-BasicCheckEvent -Result 'success' -Verification $verification `
            -Name $shareName -Comment 'Share exists'
    }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification `
        -Name $shareName -Comment 'The share does not exist'
}

function Invoke-BasicMacAddressCheck {
    param([string]$Computer, [string]$Query)
    $verification = 'macaddress'
    $filter = [string]$Query
    if ($filter -match '^\s*where\s+') { $filter = $filter -replace '^\s*where\s+', '' }
    $processor = {
        param($items)
        $found = $false
        $serviceName = ''
        $mac = ''
        foreach ($item in @($items)) {
            $found = $true
            $serviceName = [string]$item.ServiceName
            $mac = [string]$item.MACAddress
        }
        if (-not $found) { return $null }
        return @{ Found = $true; ServiceName = $serviceName; MACAddress = $mac }
    }
    $parameters = @{
        Computer = $Computer
        ClassName = 'Win32_NetworkAdapterConfiguration'
        Processor = $processor
    }
    if (-not [string]::IsNullOrWhiteSpace($filter)) { $parameters.Filter = $filter }
    $result = Invoke-RemoteQuery @parameters
    if ($result -and $result.Found) {
        $serviceName = [string]$result.ServiceName
        $mac = [string]$result.MACAddress
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $Query `
            -Comment "Service Name=$serviceName, MACAddress=$mac" -Variables @{ field2 = $mac }
    }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Query `
        -Comment 'Device does not exist'
}

function Invoke-BasicTimeZoneCorrectCheck {
    param([string]$Computer, [string]$ComputerName, [string]$TimeZoneOffset)
    $verification = 'timezonecorrect'
    if ([string]::IsNullOrWhiteSpace($ComputerName)) { $ComputerName = $Computer }
    $offset = [string]$TimeZoneOffset
    if ([string]::IsNullOrWhiteSpace($offset)) {
        $processor = {
            param($items)
            $cs = $items | Select-Object -First 1
            if (-not $cs) { return $null }
            return @{ CurrentTimeZone = [string]$cs.CurrentTimeZone }
        }
        $result = Invoke-RemoteQuery -Computer $Computer -ClassName 'Win32_ComputerSystem' -Processor $processor
        $offset = if ($result) { [string]$result.CurrentTimeZone } else { '' }
    }
    $timeZone = 'Unknown'
    $correct = $false
    $map = @{
        '2' = @{ Name = 'NSW'; Offset = '600' }
        '3' = @{ Name = 'VIC'; Offset = '600' }
        '4' = @{ Name = 'QLD'; Offset = '600' }
        '5' = @{ Name = 'SA'; Offset = '570' }
        '6' = @{ Name = 'WA'; Offset = '480' }
        '7' = @{ Name = 'TAS'; Offset = '600' }
    }
    $postCodeCharacter = ''
    if ($ComputerName.Length -ge 2) { $postCodeCharacter = $ComputerName.Substring(1, 1) }
    if ($map.ContainsKey($postCodeCharacter)) {
        $timeZone = [string]$map[$postCodeCharacter].Name
        $correct = ($offset -eq [string]$map[$postCodeCharacter].Offset)
    }
    if ($correct) {
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $timeZone `
            -Comment "TimeZoneOffset: $offset"
    }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $timeZone `
        -Comment "TimeZoneOffset: $offset"
}

function Invoke-BasicDesktopIconExistsCheck {
    param([string]$Computer, [string]$Filename, [string]$DesktopPath)
    $verification = 'desktopiconexists'
    if ([string]::IsNullOrWhiteSpace($Filename)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name '' `
            -Comment 'File does not exist: '
    }
    $processor = {
        param($items)
        $cs = $items | Select-Object -First 1
        if (-not $cs) { return $null }
        return @{ UserName = [string]$cs.UserName }
    }
    $result = Invoke-RemoteQuery -Computer $Computer -ClassName 'Win32_ComputerSystem' -Processor $processor
    $userName = if ($result) { [string]$result.UserName } else { '' }
    if ([string]::IsNullOrWhiteSpace($userName)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name '' `
            -Comment 'No user logged on'
    }
    $user = $userName.Split([char]92)[-1]
    if ([string]::IsNullOrWhiteSpace($DesktopPath)) {
        $path = "\\$Computer\d$\Documents and Settings\$user\Desktop\$Filename"
    } else {
        $path = Join-Path -Path $DesktopPath -ChildPath $Filename -ErrorAction SilentlyContinue
        if (-not $path) { $path = $Filename }
    }
    $exists = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($Path)
        return Test-Path -LiteralPath $Path -ErrorAction SilentlyContinue
    } -ArgumentList @($path)
    $variables = @{ field1 = $userName }
    if ($exists) {
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name '' `
            -Comment "File exists: $Filename" -Variables $variables
    }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name '' `
        -Comment "File does not exist: $Filename" -Variables $variables
}

function Invoke-BasicWin32NtLogEventCheck {
    param([string]$Computer, [string]$EventCode, [string]$DaysAgo)
    $verification = 'win32_ntlogevent'
    $code = [int]0
    if ([string]::IsNullOrWhiteSpace($EventCode) -or -not [int]::TryParse($EventCode, [ref]$code)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name "EventCode=$EventCode" -Comment 'Could not query CacheInfo'
    }
    $days = [int]1
    if (-not [int]::TryParse($DaysAgo, [ref]$days) -or $days -lt 0) { $days = 1 }
    try { $startDate = [DateTime]::Today.AddDays(-$days) } catch { $startDate = [DateTime]::Today }
    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($EventCode, [DateTime]$StartDate)
        try {
            $events = @(Get-WinEvent -LogName System -FilterXPath "*[System[EventID=$EventCode]]" -ErrorAction Stop)
            $matches = @()
            foreach ($event in $events) {
                if ($event.TimeCreated -ge $StartDate) {
                    $matches += @{ TimeGenerated = $event.TimeCreated.ToString('o'); EventCode = [string]$event.Id }
                }
            }
            return @{ QuerySucceeded = $true; Events = $matches }
        } catch {
            if ($_.Exception.Message -match 'No events were found') {
                return @{ QuerySucceeded = $true; Events = @() }
            }
            return $null
        }
    } -ArgumentList @($code, $startDate)
    if ($null -eq $nativeResult) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name 'Could not query CacheInfo' -Comment ''
    }
    $events = @()
    $x = 0
    foreach ($item in @($nativeResult.Events)) {
        if (-not $item) { continue }
        $variables = @{}
        if ($x -eq 0) { $variables['field1'] = [string]$item.TimeGenerated }
        elseif ($x -eq 1) { $variables['field2'] = [string]$item.TimeGenerated }
        $events += New-BasicCheckEvent -Result 'success' -Verification $verification `
            -Name "EventCode=$EventCode" -Comment ([string]$item.TimeGenerated) -Variables $variables
        $x++
    }
    return $events
}

function Invoke-BasicWmiObjectsDataHealthCheck {
    param([string]$Computer, [string]$Path)
    $verification = 'wmiobjectsdatahealth'
    if ([string]::IsNullOrWhiteSpace($Path)) { $Path = "\\$Computer\admin$\system32\wbem\repository\FS\objects.data" }
    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($Path)
        if (-not (Test-Path -LiteralPath $Path -ErrorAction SilentlyContinue)) { return @{ Exists = $false } }
        try {
            $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
            return @{ Exists = $true; LastWriteTime = $item.LastWriteTime }
        } catch { return $null }
    } -ArgumentList @($Path)
    if (-not $nativeResult -or -not $nativeResult.Exists) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Path `
            -Comment 'Can not connect to file' -Variables @{ field2 = 'WMI Cactus Possibly' }
    }
    $days = [int]([DateTime]::Now - [DateTime]$nativeResult.LastWriteTime).TotalDays
    if ($days -gt 7) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name "$Path file $days days old" -Comment 'WMI Cactus - Please Repair' `
            -Variables @{ field2 = 'WMI Cactus' }
    }
    return New-BasicCheckEvent -Result 'success' -Verification $verification `
        -Name "objects.data file last modified$days days ago." -Comment ''
}

function ConvertTo-RemoteScannerNetworkAddress {
    param([string]$Address, [string]$SubnetMask)
    try {
        $addressParts = @($Address.Split('.') | ForEach-Object { [int]$_ })
        $maskParts = @($SubnetMask.Split('.') | ForEach-Object { [int]$_ })
        if ($addressParts.Count -ne 4 -or $maskParts.Count -ne 4) { return $null }
        $network = @()
        for ($i = 0; $i -lt 4; $i++) {
            if ($addressParts[$i] -lt 0 -or $addressParts[$i] -gt 255 -or
                $maskParts[$i] -lt 0 -or $maskParts[$i] -gt 255) { return $null }
            $value = [byte]($addressParts[$i] -band $maskParts[$i])
            $network += [string]$value
        }
        return ($network -join '.')
    } catch { return $null }
}

function Invoke-BasicIpSubnetCheck {
    param([string]$Computer, [string]$Address)
    $verification = 'ipsubnet'
    if ([string]::IsNullOrWhiteSpace($Address)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Address `
            -Comment 'Failed to retrieve subnet mask'
    }
    $wantedAddress = [string]$Address
    $processor = {
        param($items)
        $match = $null
        foreach ($item in @($items)) {
            $ips = @($item.IPAddress)
            $masks = @($item.IPSubnet)
            for ($i = 0; $i -lt $ips.Count; $i++) {
                if ($i -ge $masks.Count) { continue }
                if ([string]$ips[$i] -ieq $wantedAddress) {
                    $match = @{ Address = [string]$ips[$i]; SubnetMask = [string]$masks[$i] }
                    break
                }
            }
            if ($match) { break }
        }
        if (-not $match) { return $null }
        return $match
    }
    $result = Invoke-RemoteQuery -Computer $Computer -ClassName 'Win32_NetworkAdapterConfiguration' `
        -Filter 'IPEnabled=True' -Processor $processor
    if ($result) {
        $network = ConvertTo-RemoteScannerNetworkAddress -Address ([string]$result.Address) `
            -SubnetMask ([string]$result.SubnetMask)
        if ($network) {
            return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $Address `
                -Comment $network -Variables @{ field1 = $network }
        }
    }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Address `
        -Comment 'Failed to retrieve subnet mask'
}

function Invoke-BasicGetDnsServerSearchOrderCheck {
    param([string]$Computer, [string]$Query)
    $verification = 'getdnsserversearchorder'
    $filter = [string]$Query
    if ($filter -match '^\s*where\s+') { $filter = $filter -replace '^\s*where\s+', '' }
    $processor = {
        param($items)
        $found = $false
        $serviceName = ''
        $searchOrder = ''
        foreach ($item in @($items)) {
            $found = $true
            $serviceName = [string]$item.ServiceName
            foreach ($value in @($item.DNSServerSearchOrder)) {
                if ($null -ne $value) { $searchOrder += [string]$value + ', ' }
            }
        }
        if (-not $found) { return $null }
        return @{ Found = $true; ServiceName = $serviceName; SearchOrder = $searchOrder }
    }
    $parameters = @{
        Computer = $Computer
        ClassName = 'Win32_NetworkAdapterConfiguration'
        Processor = $processor
    }
    if (-not [string]::IsNullOrWhiteSpace($filter)) { $parameters.Filter = $filter }
    $result = Invoke-RemoteQuery @parameters
    if ($result -and $result.Found) {
        $serviceName = [string]$result.ServiceName
        $searchOrder = [string]$result.SearchOrder
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $Query `
            -Comment "ServiceName=$serviceName, DNSServerSearchOrder=$searchOrder" `
            -Variables @{ FailureSummary = $searchOrder }
    }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Query `
        -Comment 'Device does not exist'
}

function Invoke-BasicDhcpSettingsCheck {
    param([string]$Computer, [string]$Query)
    $verification = 'dhcpsettings'
    $filter = [string]$Query
    if ($filter -match '^\s*where\s+') { $filter = $filter -replace '^\s*where\s+', '' }
    $processor = {
        param($items)
        $found = $false
        $serviceName = ''
        $dhcpServer = ''
        $dhcpEnabled = ''
        foreach ($item in @($items)) {
            $found = $true
            $serviceName = [string]$item.ServiceName
            $dhcpServer = if ($item.DHCPServer) { @($item.DHCPServer) -join ', ' } else { '' }
            $dhcpEnabled = [string]$item.DHCPEnabled
        }
        if (-not $found) { return $null }
        return @{ Found = $true; ServiceName = $serviceName; DHCPServer = $dhcpServer; DHCPEnabled = $dhcpEnabled }
    }
    $parameters = @{
        Computer = $Computer
        ClassName = 'Win32_NetworkAdapterConfiguration'
        Processor = $processor
    }
    if (-not [string]::IsNullOrWhiteSpace($filter)) { $parameters.Filter = $filter }
    $result = Invoke-RemoteQuery @parameters
    if ($result -and $result.Found) {
        $serviceName = [string]$result.ServiceName
        $dhcpServer = [string]$result.DHCPServer
        $dhcpEnabled = [string]$result.DHCPEnabled
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $Query `
            -Comment "Service Name=$serviceName, DHCP Enabled=$dhcpEnabled, DHCP Server=$dhcpServer" `
            -Variables @{ field2 = $dhcpServer }
    }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Query `
        -Comment 'Device does not exist'
}
