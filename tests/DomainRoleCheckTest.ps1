$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$success = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'domainrole'
Write-Host "Local domain role: $($success.Result) $($success.Name) $($success.Comment)"
$knownRoles = @('Standalone Workstation', 'Member Workstation', 'Standalone Server', 'Member Server', 'Backup Domain Controller', 'Primary Domain Controller')
if ($success.Result -ne 'success' -or $knownRoles -notcontains $success.Comment) { throw 'Local domain role did not return a known role mapping' }
$failure = Invoke-RemoteScannerCheck -Computer 'remote-scanner-no-such-host.invalid' -Type 'domainrole'
Write-Host "Invalid host: $($failure.Result) $($failure.Comment)"
if ($failure.Result -ne 'failure') { throw 'Invalid host did not fail' }
Write-Host 'Domain-role port: success'
