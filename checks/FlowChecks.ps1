function Invoke-RemoteScannerPowerAction {
    param([string]$Computer, [string]$Operation, [int]$Flags, [string]$ActionName, [bool]$DryRun)
    $verification = $Operation.ToLowerInvariant()
    $variables = @{ flags = [string]$Flags }
    if ($DryRun) {
        $variables.dryrun = 'true'
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $ActionName `
            -Comment "Dry run: $ActionName" -Variables $variables
    }
    $powerScript = {
        param($flags)
        try {
            $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
            $result = $os.Win32ShutDown([uint32]$flags, [uint32]0)
            return [string][int]$result.ReturnValue
        } catch {
            try {
                $os = Get-WmiObject Win32_OperatingSystem -ErrorAction Stop
                $result = $os.Win32ShutDown([uint32]$flags, [uint32]0)
                return [string][int]$result.ReturnValue
            } catch { return "ERROR:$($_.Exception.Message)" }
        }
    }
    $result = Invoke-RemotePowerShellCommand -Computer $Computer `
        -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock $powerScript -ArgumentList @([string]$Flags)
    if ([string]$result -match '^ERROR:') {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $ActionName `
            -Comment ([string]$result) -Variables $variables
    }
    if ([string]::IsNullOrWhiteSpace([string]$result)) {
        try {
            $option = New-CimSessionOption -Protocol DCOM -ErrorAction Stop
            $session = New-CimSession -ComputerName $Computer -SessionOption $option -ErrorAction Stop
            $os = Get-CimInstance Win32_OperatingSystem -CimSession $session -ErrorAction Stop
            $methodResult = Invoke-CimMethod -InputObject $os -MethodName 'Win32ShutDown' `
                -Arguments @{ Flags = [uint32]$Flags; Reserved = [uint32]0 } -ErrorAction Stop
            $result = [string][int]$methodResult.ReturnValue
        } catch { $result = "ERROR:$($_.Exception.Message)" } finally {
            if ($session) { $null = Remove-CimSession -CimSession $session -ErrorAction SilentlyContinue }
        }
    }
    try { $rc = [int][string]$result } catch {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $ActionName `
            -Comment "rc=$result" -Variables $variables
    }
    if ($rc -eq 0) {
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $ActionName `
            -Comment '' -Variables $variables
    }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $ActionName `
        -Comment "rc=$rc" -Variables $variables
}

function Invoke-BasicFlowCheck {
    param([string]$Computer, [string]$Operation, [string]$Time, [bool]$Force, [bool]$DryRun)
    $verification = $Operation.ToLowerInvariant()
    switch ($verification) {
        'reboot' {
            $flags = if ($Force) { 6 } else { 2 }
            $actionName = if ($Force) { 'Forced reboot' } else { 'Reboot' }
            return Invoke-RemoteScannerPowerAction -Computer $Computer -Operation $verification `
                -Flags $flags -ActionName $actionName -DryRun $DryRun
        }
        'shutdown' {
            $flags = if ($Force) { 5 } else { 1 }
            $actionName = if ($Force) { 'Forced Shutdown' } else { 'Shutdown' }
            return Invoke-RemoteScannerPowerAction -Computer $Computer -Operation $verification `
                -Flags $flags -ActionName $actionName -DryRun $DryRun
        }
        'sleep' {
            if ([string]::IsNullOrWhiteSpace($Time)) { $Time = '0' }
            try { $sleepSeconds = [int]$Time } catch {
                return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Time -Comment 'Invalid sleep time'
            }
            if ($sleepSeconds -lt 0) {
                return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Time -Comment 'Invalid sleep time'
            }
            $watch = [System.Diagnostics.Stopwatch]::StartNew()
            Start-Sleep -Seconds $sleepSeconds
            $watch.Stop()
            return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $Time `
                -Comment "Slept for $sleepSeconds seconds." -Variables @{ elapsedms = [string]$watch.ElapsedMilliseconds }
        }
        'quit' {
            return New-BasicCheckEvent -Result 'success' -Verification 'quit' -Name 'Finishing' -Comment 'All Done' `
                -Variables @{ status = 'Finished'; stoprequested = 'true' }
        }
        default {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Operation -Comment "Unknown flow action: $verification"
        }
    }
}
