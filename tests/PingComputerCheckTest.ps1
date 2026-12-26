$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$success = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'pingcomputer'
Write-Host "Local ping: $($success.Result) $($success.Name) $($success.Comment)"
if ($success.Result -ne 'success' -or $success.Name -ne 'On-line') { throw 'Local ping did not report On-line' }
$failure = Invoke-RemoteScannerCheck -Computer 'remote-scanner-no-such-host.invalid' -Type 'pingcomputer'
Write-Host "Invalid host: $($failure.Result) $($failure.Name) $($failure.Comment)"
if ($failure.Result -ne 'failure') { throw 'Invalid host did not fail' }
Write-Host 'Ping-computer port: success'
