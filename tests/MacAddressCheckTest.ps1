$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$success = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'macaddress' -Parameters @{ query = '' }
Write-Host "Local adapter query: $($success.Result) $($success.Comment)"
if ($success.Result -ne 'success' -or $success.Comment -notmatch 'Service Name=') { throw 'Local adapter query did not return a service/MAC result' }
$failure = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'macaddress' -Parameters @{
    query = "ServiceName='NoSuchAdapter-PortTest'"
}
Write-Host "Missing adapter query: $($failure.Result) $($failure.Comment)"
if ($failure.Result -ne 'failure' -or $failure.Comment -notmatch 'Device does not exist') { throw 'Missing adapter did not return the legacy failure' }
Write-Host 'MAC-address port: success'
