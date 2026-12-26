$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$success = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'connecttowmi'
Write-Host "Local WMI connection: $($success.Result) $($success.Name) $($success.Comment)"
if ($success.Result -ne 'success' -or $success.Comment -notmatch 'Integrated authentication') { throw 'Local WMI connection did not succeed' }
$failure = Invoke-RemoteScannerCheck -Computer 'remote-scanner-no-such-host.invalid' -Type 'connecttowmi'
Write-Host "Invalid host: $($failure.Result) $($failure.Comment)"
if ($failure.Result -ne 'failure') { throw 'Invalid host did not fail' }
Write-Host 'Connect-to-WMI port: success'
