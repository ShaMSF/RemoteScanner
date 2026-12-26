$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$success = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'getcomputername'
Write-Host "Local computer name: $($success.Result) $($success.Name) $($success.Comment)"
if ($success.Result -ne 'success' -or [string]::IsNullOrWhiteSpace([string]$success.Name)) { throw 'Local computer name did not succeed' }
$failure = Invoke-RemoteScannerCheck -Computer 'remote-scanner-no-such-host.invalid' -Type 'getcomputername'
Write-Host "Invalid host: $($failure.Result) $($failure.Comment)"
if ($failure.Result -ne 'failure') { throw 'Invalid host did not fail' }
Write-Host 'Get-computer-name port: success'
