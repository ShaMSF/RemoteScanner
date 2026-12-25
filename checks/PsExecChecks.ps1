function Invoke-BasicPsExecCheck {
    param(
        [string]$Computer,
        [string]$Command,
        [string]$Arguments,
        [int]$TimeoutSeconds = 30
    )
    if ([string]::IsNullOrWhiteSpace($Command)) {
        return New-BasicCheckEvent -Result 'failure' -Verification 'psexec' `
            -Name $Command -Comment 'Missing command parameter'
    }
    if ($TimeoutSeconds -lt 1) { $TimeoutSeconds = 30 }

    $projectRoot = Split-Path $PSScriptRoot -Parent
    $psexecPath = Join-Path $projectRoot 'tools\PsExec\PsExec64.exe'
    if (-not (Test-Path -LiteralPath $psexecPath)) {
        $psexecPath = Join-Path $projectRoot 'tools\PsExec\PsExec.exe'
    }
    if (-not (Test-Path -LiteralPath $psexecPath)) {
        return New-BasicCheckEvent -Result 'failure' -Verification 'psexec' `
            -Name $Command -Comment 'PsExec was not found in tools\PsExec'
    }

    $computerName = [string][char]92 + [string][char]92 + $Computer
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $psexecPath
    $psi.Arguments = "$computerName -accepteula -nobanner $Command $Arguments"
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $psi
    $timedOut = $false
    try {
        [void]$process.Start()
        $stdout = $process.StandardOutput.ReadToEnd()
        $stderr = $process.StandardError.ReadToEnd()
        if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
            $timedOut = $true
            $process.Kill()
        }
        $process.WaitForExit()
        $exitCode = if ($timedOut) { -1 } else { [int]$process.ExitCode }
    } catch {
        return New-BasicCheckEvent -Result 'failure' -Verification 'psexec' `
            -Name $Command -Comment "PsExec could not be started: $($_.Exception.Message)"
    } finally {
        $process.Dispose()
    }

    $output = ("$stdout$stderr").Replace([string][char]0, '')
    $variables = @{
        psexecoutput = $output
        psexecexitcode = [string]$exitCode
    }
    if ($timedOut) {
        return New-BasicCheckEvent -Result 'failure' -Verification 'psexec' `
            -Name $Command -Comment "PsExec timed out after $TimeoutSeconds seconds" -Variables $variables
    }
    if ($exitCode -ne 0) {
        return New-BasicCheckEvent -Result 'failure' -Verification 'psexec' `
            -Name $Command -Comment "PsExec exit code: $exitCode $output" -Variables $variables
    }
    return New-BasicCheckEvent -Result 'success' -Verification 'psexec' `
        -Name $Command -Comment 'Remote command completed' -Variables $variables
}
