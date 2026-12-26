$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$success = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'getdnsserversearchorder' -Parameters @{ query = '' }
Write-Host "Local DNS search-order query: $($success.Result) $($success.Comment)"
if ($success.Result -ne 'success' -or $success.Comment -notmatch 'DNSServerSearchOrder=') { throw 'Local DNS search-order query did not return a result' }
if (-not $success.Variables.ContainsKey('FailureSummary')) { throw 'FailureSummary variable was not returned' }
$failure = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'getdnsserversearchorder' -Parameters @{
    query = "ServiceName='NoSuchAdapter-PortTest'"
}
Write-Host "Missing adapter query: $($failure.Result) $($failure.Comment)"
if ($failure.Result -ne 'failure' -or $failure.Comment -notmatch 'Device does not exist') { throw 'Missing adapter did not return the legacy failure' }
Write-Host 'Get-DNS-server-search-order port: success'
