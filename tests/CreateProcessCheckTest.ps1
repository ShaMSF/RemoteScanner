$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$success = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'createprocess' -Parameters @{
    name = 'cmd.exe /c echo RemoteScannerCreateProcess'
}
Write-Host "Create process: $($success.Result) $($success.Comment)"
if ($success.Result -ne 'success' -or $success.Comment -notmatch 'Created process ID') { throw 'Valid command did not create a process' }
$failure = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'createprocess' -Parameters @{
    name = 'remote-scanner-no-such-command-123'
}
Write-Host "Invalid command: $($failure.Result) $($failure.Comment)"
if ($failure.Result -ne 'failure') { throw 'Invalid command did not fail' }
Write-Host 'Create-process port: success'
