$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$success = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'lastbootuptime'
Write-Host "Local boot time: $($success.Result) $($success.Name) $($success.Comment)"
if ($success.Result -ne 'success' -or [string]::IsNullOrWhiteSpace([string]$success.Name) -or $success.Comment -notmatch 'Uptime') { throw 'Local boot-time check did not succeed' }
$failure = Invoke-RemoteScannerCheck -Computer 'remote-scanner-no-such-host.invalid' -Type 'lastbootuptime'
Write-Host "Invalid host: $($failure.Result) $($failure.Comment)"
if ($failure.Result -ne 'failure') { throw 'Invalid host did not fail' }
Write-Host 'Last-boot-time port: success'
