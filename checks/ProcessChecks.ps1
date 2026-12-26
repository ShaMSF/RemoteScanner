function Invoke-BasicProcessCheck {
    param(
        [string]$Computer,
        [string]$ProcessName,
        [switch]$Invert
    )
    $verification = if ($Invert) { 'processrunningerror' } else { 'processrunning' }
    if ([string]::IsNullOrWhiteSpace($ProcessName)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name $ProcessName -Comment 'Missing process name parameter'
    }

    $processName = $ProcessName.Trim()
    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($Name)
        $name = $Name -replace '\.exe$', ''
        $process = Get-Process -Name $name -ErrorAction SilentlyContinue
        if ($process) { return 1 }
        return 0
    } -ArgumentList @($processName)

    if ($null -ne $nativeResult) {
        $running = ([int]$nativeResult -eq 1)
    } else {
        $running = $false
        $names = @($processName)
        if ($processName -notmatch '\.[a-z0-9]+$') { $names += "$processName.exe" }
        foreach ($name in $names) {
            $escapedName = $name.Replace("'", "\'")
            $filter = "Name='$escapedName'"
            $processor = { param($items) return (@($items).Count -gt 0) }
            $result = Invoke-RemoteQuery -Computer $Computer -ClassName Win32_Process `
                -Filter $filter -Processor $processor
            if ($result) { $running = $true; break }
        }
    }

    if ($Invert) {
        if ($running) {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification `
                -Name $processName -Comment 'Process is running'
        }
        return New-BasicCheckEvent -Result 'success' -Verification $verification `
            -Name $processName -Comment 'Process is not running'
    }
    if ($running) {
        return New-BasicCheckEvent -Result 'success' -Verification $verification `
            -Name $processName -Comment 'Process is running'
    }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification `
        -Name $processName -Comment 'Process is not running or could not be queried'
}


function Invoke-BasicProcessKillCheck {
    param([string]$Computer, [string]$ProcessName, [int]$ProcessId)
    $verification = 'processkill'
    if ([string]::IsNullOrWhiteSpace($ProcessName) -and $ProcessId -le 0) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name $ProcessName -Comment 'Missing process name or id parameter'
    }
    $name = $ProcessName.Trim() -replace '\.exe$', ''
    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($Name, $Id)
        try {
            $process = $null
            if ($Id -gt 0) { $process = Get-Process -Id $Id -ErrorAction SilentlyContinue }
            else { $process = Get-Process -Name $Name -ErrorAction SilentlyContinue }
            if (-not $process) { return 'NOTRUNNING' }
            $names = @()
            foreach ($item in @($process)) {
                $names += $item.ProcessName
                [void]$item.Kill()
                [void]$item.WaitForExit(5000)
            }
            return $names -join ','
        } catch { return $null }
    } -ArgumentList @($name, $ProcessId)

    if ($null -ne $nativeResult -and $nativeResult -ne 'NOTRUNNING') {
        return New-BasicCheckEvent -Result 'success' -Verification $verification `
            -Name $ProcessName -Comment "Killed process: $nativeResult"
    }
    if ($nativeResult -eq 'NOTRUNNING') {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name $ProcessName -Comment 'Process is not running'
    }

    $filterName = $ProcessName
    if ($filterName -notmatch '\.[a-z0-9]+$') { $filterName += '.exe' }
    $escapedName = $filterName.Replace("'", "''")
    $processor = {
        param($items)
        if (@($items).Count -eq 0) { return 'NOTRUNNING' }
        return 'RUNNING'
    }
    $result = Invoke-RemoteQuery -Computer $Computer -ClassName Win32_Process `
        -Filter "Name='$escapedName'" -Processor $processor
    if ($result -eq 'NOTRUNNING') {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name $ProcessName -Comment 'Process is not running'
    }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification `
        -Name $ProcessName -Comment 'Process is running but could not be killed'
}

function Invoke-BasicCreateProcessCheck {
    param([string]$Computer, [string]$Name)
    $verification = 'createprocess'
    if ([string]::IsNullOrWhiteSpace($Name)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Name -Comment 'Missing process name parameter'
    }
    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($CommandLine)
        try {
            $parts = $CommandLine -split '\s+', 2
            $executable = $parts[0].Trim().Trim('"')
            if ([string]::IsNullOrWhiteSpace($executable)) { return @{ Success = $false; Error = 'Missing executable' } }
            $arguments = if ($parts.Count -gt 1) { $parts[1] } else { '' }
            if ([string]::IsNullOrWhiteSpace($arguments)) {
                $process = Start-Process -FilePath $executable -WindowStyle Hidden -PassThru -ErrorAction Stop
            }
            else {
                $process = Start-Process -FilePath $executable -ArgumentList $arguments -WindowStyle Hidden -PassThru -ErrorAction Stop
            }
            return @{ Success = $true; ProcessId = [int]$process.Id }
        } catch {
            return @{ Success = $false; Error = $_.Exception.Message }
        }
    } -ArgumentList @($Name)

    if ($nativeResult -and $nativeResult.Success) {
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $Name `
            -Comment "Created process ID $($nativeResult.ProcessId)"
    }
    $errorText = if ($nativeResult -and $nativeResult.Error) { [string]$nativeResult.Error } else { 'Failed to create process' }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Name `
        -Comment "Failed to create process - $errorText"
}
