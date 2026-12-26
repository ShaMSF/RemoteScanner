function ConvertTo-RemoteScannerServiceState {
    param([string]$Value)
    $lower = [string]$Value.ToLowerInvariant()
    if ($lower -match 'running') { return 'running' }
    if ($lower -match 'stopped') { return 'stopped' }
    return $lower
}

function ConvertTo-RemoteScannerStartMode {
    param([string]$Value)
    $lower = [string]$Value.ToLowerInvariant()
    if ($lower -eq 'auto' -or $lower -eq 'automatic') { return 'automatic' }
    if ($lower -eq 'manual') { return 'manual' }
    if ($lower -eq 'disabled') { return 'disabled' }
    return $lower
}

function Invoke-BasicServiceCheck {
    param(
        [string]$Computer,
        [string]$ServiceName,
        [string]$ExpectedState,
        [string]$ExpectedStartMode,
        [string]$CheckType = 'servicestate'
    )
    $verification = $CheckType.ToLowerInvariant()
    if ([string]::IsNullOrWhiteSpace($ServiceName)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name $ServiceName -Comment 'Missing service name parameter'
    }
    $serviceName = $ServiceName.Trim()
    $state = $null
    $startMode = $null

    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($Name)
        $service = Get-Service -Name $Name -ErrorAction SilentlyContinue
        if (-not $service) { return 'NOTFOUND' }
        $state = [string]$service.Status
        $startMode = ''
        $escapedName = $Name.Replace("'", "\'")
        $info = Get-CimInstance Win32_Service -Filter "Name='$escapedName'" `
            -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($info) { $startMode = [string]$info.StartMode }
        return "$state|$startMode"
    } -ArgumentList @($serviceName)

    if ($nativeResult -eq 'NOTFOUND') {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name $serviceName -Comment 'Service does not exist'
    }

    if ($null -ne $nativeResult) {
        $parts = [string]$nativeResult -split '\|', 2
        $state = $parts[0]
        if ($parts.Count -gt 1) { $startMode = $parts[1] }
    }

    if ($null -eq $state -or ($verification -ne 'servicestate' -and [string]::IsNullOrWhiteSpace($startMode))) {
        $escapedName = $serviceName.Replace("'", "\'")
        $filter = "Name='$escapedName'"
        $processor = {
            param($items)
            if (@($items).Count -eq 0) { return 'NOTFOUND' }
            $service = @($items)[0]
            return "$([string]$service.State)|$([string]$service.StartMode)"
        }
        $cimResult = Invoke-RemoteQuery -Computer $Computer -ClassName Win32_Service `
            -Filter $filter -Processor $processor
        if ($cimResult -eq 'NOTFOUND') {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification `
                -Name $serviceName -Comment 'Service does not exist'
        }
        if ($cimResult) {
            $parts = [string]$cimResult -split '\|', 2
            $state = $parts[0]
            if ($parts.Count -gt 1) { $startMode = $parts[1] }
        }
    }

    $variables = @{}
    if ($state) { $variables['servicestate'] = [string]$state }
    if ($startMode) { $variables['servicestartmode'] = [string]$startMode }
    $actualState = if ($state) { ConvertTo-RemoteScannerServiceState -Value $state } else { $null }
    $actualStartMode = if ($startMode) { ConvertTo-RemoteScannerStartMode -Value $startMode } else { $null }
    $expectedState = if ($ExpectedState) { ConvertTo-RemoteScannerServiceState -Value $ExpectedState } else { $null }
    $expectedStartMode = if ($ExpectedStartMode) { ConvertTo-RemoteScannerStartMode -Value $ExpectedStartMode } else { $null }

    if ($verification -eq 'servicestartmodeerror') {
        if (-not $expectedStartMode) {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification `
                -Name $serviceName -Comment 'Missing expected start mode parameter' -Variables $variables
        }
        if (-not $actualStartMode) {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification `
                -Name $serviceName -Comment 'Service start mode could not be determined' -Variables $variables
        }
        if ($actualStartMode -eq $expectedStartMode) {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification `
                -Name $serviceName -Comment "Start mode matches expected value: $expectedStartMode" -Variables $variables
        }
        return New-BasicCheckEvent -Result 'success' -Verification $verification `
            -Name $serviceName -Comment "Start mode does not match expected value: $expectedStartMode" -Variables $variables
    }

    if ($verification -eq 'servicestate' -and $expectedState) {
        if (-not $actualState) {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification `
                -Name $serviceName -Comment 'Service state could not be determined' -Variables $variables
        }
        if ($actualState -ne $expectedState) {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification `
                -Name $serviceName -Comment "Expecting state: $expectedState Actual state: $actualState" -Variables $variables
        }
    }
    if ($verification -eq 'servicestartmode' -and $expectedStartMode) {
        if (-not $actualStartMode) {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification `
                -Name $serviceName -Comment 'Service start mode could not be determined' -Variables $variables
        }
        if ($actualStartMode -ne $expectedStartMode) {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification `
                -Name $serviceName -Comment "Expecting start mode: $expectedStartMode Actual start mode: $actualStartMode" -Variables $variables
        }
    }

    $comment = if ($state -and $startMode) { "State: $state Start mode: $startMode" }
        elseif ($state) { "Service state: $state" }
        elseif ($startMode) { "Service start mode: $startMode" }
        else { 'Service information could not be determined' }
    $result = if ($comment -eq 'Service information could not be determined') { 'failure' } else { 'success' }
    return New-BasicCheckEvent -Result $result -Verification $verification `
        -Name $serviceName -Comment $comment -Variables $variables
}


function Invoke-BasicServiceActionCheck {
    param([string]$Computer, [string]$ServiceName, [string]$Action, [string]$StartMode)
    $action = $Action.ToLowerInvariant()
    $verification = switch ($action) {
        'start' { 'servicestart' }
        'stop' { 'servicestop' }
        'setstartmode' { 'servicesetstartmode' }
        default { $action }
    }
    if ([string]::IsNullOrWhiteSpace($ServiceName)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name $ServiceName -Comment 'Missing service name parameter'
    }
    $serviceName = $ServiceName.Trim()
    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($Name, $Action, $StartMode)
        try {
            $service = Get-Service -Name $Name -ErrorAction Stop
            switch ($Action) {
                'start' {
                    if ($service.Status -ne 'Running') {
                        $service.Start()
                        [void]$service.WaitForStatus('Running', '00:00:15')
                    }
                    return [string]$service.Status
                }
                'stop' {
                    if ($service.Status -ne 'Stopped') {
                        $service.Stop()
                        [void]$service.WaitForStatus('Stopped', '00:00:15')
                    }
                    return [string]$service.Status
                }
                'setstartmode' {
                    $escapedName = $Name.Replace("'", "''")
                    $cimService = Get-CimInstance Win32_Service -Filter "Name='$escapedName'" -ErrorAction Stop
                    $result = Invoke-CimMethod -InputObject $cimService -MethodName ChangeStartMode `
                        -Arguments @{ StartMode = $StartMode } -ErrorAction Stop
                    return [string]$result.ReturnValue
                }
            }
        } catch { return "ERROR: $($_.Exception.Message)" }
    } -ArgumentList @($serviceName, $action, $StartMode)

    if ($null -ne $nativeResult) {
        if ($nativeResult -like 'ERROR:*') {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification `
                -Name $serviceName -Comment $nativeResult
        }
        if ($action -eq 'setstartmode') {
            if ([int]$nativeResult -eq 0) {
                return New-BasicCheckEvent -Result 'success' -Verification $verification `
                    -Name $serviceName -Comment "Start mode set to $StartMode"
            }
            return New-BasicCheckEvent -Result 'failure' -Verification $verification `
                -Name $serviceName -Comment "ChangeStartMode returned $nativeResult"
        }
        $actualState = ConvertTo-RemoteScannerServiceState -Value $nativeResult
        $expectedState = if ($action -eq 'start') { 'running' } else { 'stopped' }
        if ($actualState -eq $expectedState) {
            return New-BasicCheckEvent -Result 'success' -Verification $verification `
                -Name $serviceName -Comment "Service state: $nativeResult"
        }
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name $serviceName -Comment "Service action could not be completed: $nativeResult"
    }

    $escapedName = $serviceName.Replace("'", "''")
    $processor = {
        param($items)
        if (@($items).Count -eq 0) { return 'NOTFOUND' }
        return 'FOUND'
    }
    $found = Invoke-RemoteQuery -Computer $Computer -ClassName Win32_Service `
        -Filter "Name='$escapedName'" -Processor $processor
    if ($found -eq 'NOTFOUND') {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name $serviceName -Comment 'Service does not exist'
    }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification `
        -Name $serviceName -Comment 'Service action could not be completed'
}
