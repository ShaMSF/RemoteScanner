$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$success = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'timezonecorrect' -Parameters @{
    computername = 'A2-PC'
    timezoneoffset = '600'
}
Write-Host "Matching timezone: $($success.Result) $($success.Name) $($success.Comment)"
if ($success.Result -ne 'success' -or $success.Name -ne 'NSW' -or $success.Comment -notmatch 'TimeZoneOffset: 600') { throw 'Matching timezone did not succeed' }
$failure = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'timezonecorrect' -Parameters @{
    computername = 'A3-PC'
    timezoneoffset = '480'
}
Write-Host "Mismatched timezone: $($failure.Result) $($failure.Name) $($failure.Comment)"
if ($failure.Result -ne 'failure' -or $failure.Name -ne 'VIC' -or $failure.Comment -notmatch 'TimeZoneOffset: 480') { throw 'Mismatched timezone did not fail' }
Write-Host 'Time-zone-correct port: success'
