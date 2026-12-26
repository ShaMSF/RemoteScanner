function Invoke-BasicFileSizeCheck {
    param([string]$Computer, [string]$Operation, [string]$Path, [string]$ExpectedSize, [string]$SourceBase)
    $verification = $Operation.ToLowerInvariant()
    if ([string]::IsNullOrWhiteSpace($Path)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Path -Comment 'Missing path parameter'
    }
    if ($Path) { $Path = $Path -ireplace '%COMPUTERNAME%', $Computer }
    $resolvedPath = Resolve-RemoteScannerLocalPath -Path $Path -Base $SourceBase
    if (-not (Test-RemoteScannerLocalComputer -Computer $Computer) -and -not (Test-RemoteScannerUncPath -Path $resolvedPath)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Path `
            -Comment 'For a local path, a remote target must be a UNC path (\\host\share\path).'
    }
    $isFolder = $verification -eq 'foldersize'
    try {
        $item = Get-Item -LiteralPath $resolvedPath -Force -ErrorAction Stop
        if ($isFolder -and -not $item.PSIsContainer) {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedPath -Comment 'Folder does not exist'
        }
        if (-not $isFolder -and $item.PSIsContainer) {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedPath -Comment 'File does not exist'
        }
        if ($isFolder) {
            $totalBytes = [double]0
            $files = @(Get-ChildItem -LiteralPath $resolvedPath -Recurse -File -Force -ErrorAction SilentlyContinue)
            foreach ($file in $files) {
                try { $totalBytes += [double]$file.Length } catch {}
            }
            $megabytes = [math]::Round($totalBytes / 1000000, 0)
            return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $resolvedPath `
                -Comment ([string]$megabytes) -Variables @{ field1 = [string]$megabytes }
        }
        $kilobytes = [math]::Round([double]$item.Length / 1000, 0)
        if ($ExpectedSize -and [double]$ExpectedSize -ne $kilobytes) {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedPath `
                -Comment "Expecting:$ExpectedSize, Actual:$kilobytes"
        }
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $resolvedPath `
            -Comment ([string]$kilobytes) -Variables @{ field3 = [string]$kilobytes }
    } catch {
        $comment = if ($isFolder) { 'Folder does not exist' } else { 'File does not exist' }
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedPath -Comment $comment
    }
}

function Invoke-BasicFileDateCheck {
    param([string]$Computer, [string]$Operation, [string]$Path, [string]$Expected, [string]$SourceBase)
    $verification = $Operation.ToLowerInvariant()
    if ([string]::IsNullOrWhiteSpace($Path)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Path -Comment 'Missing path parameter'
    }
    if ($Path) { $Path = $Path -ireplace '%COMPUTERNAME%', $Computer }
    $resolvedPath = Resolve-RemoteScannerLocalPath -Path $Path -Base $SourceBase
    if (-not (Test-RemoteScannerLocalComputer -Computer $Computer) -and -not (Test-RemoteScannerUncPath -Path $resolvedPath)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Path `
            -Comment 'For a local path, a remote target must be a UNC path (\\host\share\path).'
    }
    try {
        $item = Get-Item -LiteralPath $resolvedPath -Force -ErrorAction Stop
        if ($item.PSIsContainer) {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedPath -Comment "File doesn't exist"
        }
        $actualDate = if ($verification -eq 'filedatecreated') { $item.CreationTime } else { $item.LastWriteTime }
        $actualText = $actualDate.ToString('o')
        if ([string]::IsNullOrWhiteSpace($Expected)) {
            return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $resolvedPath -Comment $actualText
        }
        $matches = ($Expected -ieq $actualText)
        if (-not $matches) {
            try {
                $expectedDate = [datetime]::Parse($Expected)
                $matches = ($expectedDate.ToUniversalTime() -eq $actualDate.ToUniversalTime())
            } catch { $matches = $false }
        }
        if ($matches) {
            return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $resolvedPath -Comment $actualText
        }
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedPath `
            -Comment "Expecting:$Expected, Actual:$actualText"
    } catch {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedPath `
            -Comment "File doesn't exist"
    }
}

function Invoke-BasicEnvironmentValueCheck {
    param([string]$Computer, [string]$Operation, [string]$Name, [string]$EnvValue, [string]$SubString)
    $verification = $Operation.ToLowerInvariant()
    if ([string]::IsNullOrWhiteSpace($Name)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Name -Comment 'Environment variable name is required'
    }
    $exists = Invoke-BasicEnvironmentVariableExistsCheck -Computer $Computer -Name $Name
    if ($exists.Result -ne 'success') {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Name -Comment 'Environment variable does not exist'
    }
    $value = [string]$exists.Variables.environmentvariable
    if ([string]::IsNullOrEmpty($value)) { $value = [string]$exists.Variables.value }
    if ($verification -eq 'environmentvariablevalue') {
        if ([string]::IsNullOrWhiteSpace($EnvValue)) {
            return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $Name -Comment $value -Variables @{ value = $value }
        }
        if ($value -ieq $EnvValue) {
            return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $Name -Comment 'Environment variable value matches' -Variables @{ value = $value }
        }
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Name `
            -Comment "Expecting:$EnvValue, Actual:$value" -Variables @{ value = $value }
    }
    if ([string]::IsNullOrWhiteSpace($SubString)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Name -Comment 'Substring is required'
    }
    if ($value.IndexOf($SubString, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) {
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $Name `
            -Comment "Environment variable contains $SubString" -Variables @{ value = $value }
    }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Name `
        -Comment "Environment variable does not contain $SubString" -Variables @{ value = $value }
}

function Read-RemoteScannerRegistryValueForReusableCheck {
    param([string]$Computer, [string]$KeyPath, [string]$ValueName)
    $script = {
        param($keyPath, $valueName)
        try {
            $key = Get-Item -LiteralPath $keyPath -ErrorAction Stop
            $value = $key.GetValue($valueName)
            if ($null -eq $value) { return $null }
            if ($value -is [byte[]]) { return 'FOUND|' + [Convert]::ToBase64String($value) }
            if ($value -is [array]) { return 'FOUND|' + (ConvertTo-Json -InputObject $value -Compress) }
            return 'FOUND|' + [string]$value
        } catch { return $null }
    }
    $result = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock $script -ArgumentList @($KeyPath, $ValueName)
    if ($result -is [string] -and $result.StartsWith('FOUND|')) { return $result }
    return $null
}

function Invoke-BasicRegistryReusableCheck {
    param(
        [string]$Computer,
        [string]$Operation,
        [string]$KeyPath,
        [string]$ValueName,
        [string]$KeyType,
        [string]$Expected,
        [string]$ErrorIfKeyDoesNotExist,
        [string]$KeyValue
    )
    $verification = $Operation.ToLowerInvariant()
    $parsed = Resolve-RemoteScannerRegistryParameters -Parameters @{ name = $KeyPath; valuename = $ValueName }
    $nativePath = $parsed.KeyPath
    $valueName = $parsed.ValueName
    $raw = Read-RemoteScannerRegistryValueForReusableCheck -Computer $Computer -KeyPath $nativePath -ValueName $valueName
    if ($null -eq $raw) {
        if ($verification -eq 'registrykeymulticontains' -or ($ErrorIfKeyDoesNotExist -ieq 'true')) {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Registry key does not exist.'
        }
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $KeyPath -Comment 'Registry key does not exist.'
    }
    $actual = $raw.Substring(6)
    if ($verification -eq 'registrykeymulticontains') {
        $parsedItems = $null
        try { $parsedItems = $actual | ConvertFrom-Json } catch { $parsedItems = $null }
        $items = @()
        if ($null -ne $parsedItems) {
            if ($parsedItems -is [System.Array]) {
                foreach ($item in $parsedItems) { $items += [string]$item }
            } else {
                $items = @([string]$parsedItems)
            }
        } else {
            $items = @($actual)
        }
        $found = @($items | Where-Object { [string]$_ -ieq $KeyValue }).Count -gt 0
        if ($found) {
            return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $KeyPath -Comment $KeyValue
        }
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath `
            -Comment "$KeyValue does not exist."
    }
    $matches = ($actual -ieq $Expected)
    if (-not $matches -and $KeyType -ieq 'REG_DWORD') {
        try { $matches = ([uint32]$actual -eq [uint32]$Expected) } catch { $matches = $false }
    }
    if ($matches) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment $actual
    }
    return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $KeyPath -Comment $actual
}

function Invoke-BasicScheduledTaskExistsCheck {
    param([string]$Computer, [string]$Name)
    $verification = 'scheduledtaskexists'
    if ([string]::IsNullOrWhiteSpace($Name)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Name -Comment 'Task name is required'
    }
    $escapedName = $Name -replace "'", "''"
    $jobProcessor = { param($items) return [bool](@($items).Count -gt 0) }
    $jobFound = Invoke-RemoteQuery -Computer $Computer -ClassName 'Win32_ScheduledJob' `
        -Filter "Command='$escapedName'" -Processor $jobProcessor
    if ($jobFound) {
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $Name -Comment 'Task exists'
    }
    $taskScript = {
        param($taskName)
        try {
            $tasks = @(Get-ScheduledTask -ErrorAction SilentlyContinue)
            $found = @($tasks | Where-Object { $_.TaskName -ieq $taskName -or $_.TaskPath -ieq $taskName }).Count -gt 0
            return $(if ($found) { 'True' } else { 'False' })
        } catch { return 'False' }
    }
    $taskFound = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock $taskScript -ArgumentList @($Name)
    if ([string]$taskFound -ieq 'True') {
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $Name -Comment 'Task exists'
    }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Name -Comment 'The task does not exist'
}

function Invoke-BasicEventLogErrorCountCheck {
    param([string]$Computer, [string]$LogFile, [int]$Hours = 24)
    $verification = 'eventlogerrorcount'
    if ([string]::IsNullOrWhiteSpace($LogFile)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $LogFile -Comment 'Log file name is required'
    }
    if ($Hours -lt 0) { $Hours = 0 }
    $eventScript = {
        param($logName, $hours)
        try { $null = Get-WinEvent -ListLog $logName -ErrorAction Stop } catch { return $null }
        $sinceMs = [int]([TimeSpan]::FromHours([double]$hours).TotalMilliseconds)
        $xpath = "*[System[TimeCreated[timediff(@SystemTime) <= $sinceMs]]] and *[System[Level=2]]"
        try {
            $events = @(Get-WinEvent -LogName $logName -FilterXPath $xpath -ErrorAction Stop)
            return [string]$events.Count
        } catch { return '0' }
    }
    $result = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock $eventScript -ArgumentList @($LogFile, [string]$Hours)
    $countText = ([string]$result).Trim()
    if ([string]::IsNullOrWhiteSpace($countText)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $LogFile -Comment 'Log not found or could not be queried'
    }
    try { $count = [int]$countText } catch {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $LogFile -Comment 'Log not found or could not be queried'
    }
    if ($count -gt 0) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $LogFile -Comment ([string]$count)
    }
    return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $LogFile -Comment '0'
}

function Invoke-BasicReusableDiskCheck {
    param([string]$Computer, [string]$Operation, [string]$DriveLetter, [string]$MinimumSize)
    $verification = $Operation.ToLowerInvariant()
    $drive = $DriveLetter.Trim().ToUpperInvariant()
    $drive = $drive -replace '[\\/]+$', ''
    if (-not $drive.EndsWith(':')) { $drive += ':' }
    $processor = {
        param($items)
        $disk = $items | Select-Object -First 1
        if (-not $disk) { return $null }
        return @{ DeviceID = [string]$disk.DeviceID; FreeSpace = [string]$disk.FreeSpace; Size = [string]$disk.Size }
    }
    $result = Invoke-RemoteQuery -Computer $Computer -ClassName 'Win32_LogicalDisk' `
        -Filter "DeviceID='$drive'" -Processor $processor
    if (-not $result) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $drive -Comment 'Drive not found'
    }
    try {
        if ($verification -eq 'freediskspace') {
            $freeMb = [math]::Round([double]$result.FreeSpace / 1000000, 0)
            $minimum = [double]0
            if ($MinimumSize) { $minimum = [double]$MinimumSize }
            if ($freeMb -le $minimum) {
                return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $drive `
                    -Comment "Free space $freeMb MB < $minimum MB" -Variables @{ field1 = [string]$freeMb }
            }
            return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $drive `
                -Comment "Free space: $freeMb MB" -Variables @{ field1 = [string]$freeMb }
        }
        $sizeMb = [math]::Round([double]$result.Size / 1000000, 0)
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $drive `
            -Comment "Drive size: $sizeMb MB" -Variables @{ field2 = [string]$sizeMb }
    } catch {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $drive -Comment 'Unable to read drive information'
    }
}

function Invoke-BasicLogicalDeviceErrorCheck {
    param([string]$Computer)
    $verification = 'logicaldeviceerror'
    $processor = {
        param($items)
        $devices = @($items)
        if ($devices.Count -eq 0) { return @{ Count = 0 } }
        $device = $devices[0]
        return @{ Count = $devices.Count; Name = [string]$device.Name; PNPDeviceID = [string]$device.PNPDeviceID }
    }
    $result = Invoke-RemoteQuery -Computer $Computer -ClassName 'CIM_LogicalDevice' `
        -Filter "Status='Error'" -Processor $processor
    if (-not $result) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Computer `
            -Comment 'Unable to query logical devices'
    }
    if ($result -and [int]$result.Count -gt 0) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $result.Name `
            -Comment "Device Error: $($result.PNPDeviceID)"
    }
    return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $Computer -Comment 'All devices are functional'
}
