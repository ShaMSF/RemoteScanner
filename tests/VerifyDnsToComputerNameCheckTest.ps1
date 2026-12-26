$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$success = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'verifydnstocomputername'
Write-Host "Local DNS verification: $($success.Result) $($success.Name) $($success.Comment)"
if ($success.Result -ne 'success') { throw 'Local DNS verification did not succeed' }
$failure = Invoke-RemoteScannerCheck -Computer 'remote-scanner-no-such-host.invalid' -Type 'verifydnstocomputername'
Write-Host "Invalid host: $($failure.Result) $($failure.Name) $($failure.Comment)"
if ($failure.Result -ne 'failure' -or $failure.Comment -notmatch 'DNS Error') { throw 'Invalid host did not return the DNS failure' }
Write-Host 'Verify-DNS-to-computer-name port: success'
