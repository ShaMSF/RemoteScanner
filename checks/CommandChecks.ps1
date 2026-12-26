function Invoke-BasicRunCheck {
    param([string]$Computer, [string]$Command, [bool]$Wait = $true)
    $verification = 'run'
    if ([string]::IsNullOrWhiteSpace($Command)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Command -Comment 'Missing command parameter'
    }
    $command = $Command -ireplace '%COMPUTERNAME%', $Computer
    try {
        if (-not $Wait) {
            $process = Start-Process -FilePath $env:ComSpec -ArgumentList '/d', '/s', '/c', $command -PassThru -ErrorAction Stop
            return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $command `
                -Comment "Command started (PID $($process.Id))"
        }
        & $env:ComSpec /d /s /c $command
        $exitCode = $LASTEXITCODE
        if ($null -eq $exitCode) { $exitCode = 0 }
        if ([int]$exitCode -eq 0) {
            return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $command -Comment ''
        }
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $command `
            -Comment "Return code=$exitCode"
    } catch {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $command `
            -Comment "Error executing process: $($_.Exception.Message)"
    }
}

function Invoke-BasicReadStdOutCheck {
    param([string]$Computer, [string]$Command, [string]$SearchString, [string]$MsgSuccess, [string]$MsgFailure)
    $verification = 'readstdout'
    if ([string]::IsNullOrWhiteSpace($Command)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Command -Comment 'Missing command parameter'
    }
    if ($null -eq $SearchString) { $SearchString = '' }
    if ([string]::IsNullOrWhiteSpace($MsgSuccess)) { $MsgSuccess = 'Search string found' }
    if ([string]::IsNullOrWhiteSpace($MsgFailure)) { $MsgFailure = 'Search string not found' }
    $command = $Command -ireplace '%COMPUTERNAME%', $Computer
    try {
        $rawOutput = & $env:ComSpec /d /s /c $command 2>$null
        $null = $LASTEXITCODE
        $output = ($rawOutput | ForEach-Object { [string]$_ }) -join "`n"
        $found = $output.IndexOf($SearchString, [System.StringComparison]::OrdinalIgnoreCase) -ge 0
        if ($found) {
            return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $command -Comment $MsgSuccess
        }
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $command -Comment $MsgFailure
    } catch {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $command `
            -Comment "Error executing process: $($_.Exception.Message)"
    }
}
