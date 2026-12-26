$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$fixture = 'C:\Windows\system32\wbem\repository\OBJECTS.DATA'
if (-not (Test-Path -LiteralPath $fixture)) { throw 'Repository OBJECTS.DATA fixture was not found' }
$age = [DateTime]::Now - (Get-Item -LiteralPath $fixture).LastWriteTime
if ($age.TotalDays -gt 7) { $fixture = $PSCommandPath }
$success = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'wmiobjectsdatahealth' -Parameters @{ path = $fixture }
Write-Host "Fresh file check: $($success.Result) $($success.Name) $($success.Comment)"
if ($success.Result -ne 'success') { throw 'Fresh file did not pass the WMI repository health check' }
$failure = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'wmiobjectsdatahealth' -Parameters @{}
Write-Host "Missing legacy path: $($failure.Result) $($failure.Comment)"
if ($failure.Result -ne 'failure' -or $failure.Comment -notmatch 'Can not connect to file') { throw 'Missing legacy path did not fail' }
if ($failure.Variables['field2'] -ne 'WMI Cactus Possibly') { throw 'Missing legacy field2 value' }
Write-Host 'WMI-objects-data-health port: success'
