$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$success = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'dhcpsettings' -Parameters @{ query = '' }
Write-Host "Local DHCP query: $($success.Result) $($success.Comment)"
if ($success.Result -ne 'success' -or $success.Comment -notmatch 'DHCP Enabled=') { throw 'Local DHCP query did not return DHCP settings' }
$failure = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'dhcpsettings' -Parameters @{
    query = "ServiceName='NoSuchAdapter-PortTest'"
}
Write-Host "Missing adapter query: $($failure.Result) $($failure.Comment)"
if ($failure.Result -ne 'failure' -or $failure.Comment -notmatch 'Device does not exist') { throw 'Missing adapter did not return the legacy failure' }
Write-Host 'DHCP-settings port: success'
