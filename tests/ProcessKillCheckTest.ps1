$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$process = Start-Process -FilePath 'ping.exe' -ArgumentList '127.0.0.1', '-n', '30' -PassThru
try {
    Start-Sleep -Seconds 1
    $event = Invoke-BasicProcessKillCheck -Computer $env:COMPUTERNAME -ProcessId $process.Id
    Write-Host "Process kill result: $($event.Result) $($event.Comment)"
    if ($event.Result -ne 'success') { throw 'Process kill did not succeed' }
    [void]$process.WaitForExit(5000)
    Write-Host "Process exited after kill: $([bool]$process.HasExited)"
    if (-not $process.HasExited) { throw 'Killed process is still running' }
} finally {
    if (-not $process.HasExited) { $process.Kill() }
    $process.Dispose()
}
