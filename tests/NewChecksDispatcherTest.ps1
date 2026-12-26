$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$path = 'C:\Windows\System32\notepad.exe'
$info = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($path)
$actual = [string]$info.FileVersion
if ([string]::IsNullOrWhiteSpace($actual)) { $actual = [string]$info.ProductVersion }
$versionEvent = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'fileversion' `
    -Parameters @{ name = $path; version = $actual }
Write-Host "File-version dispatcher result: $($versionEvent.Result) $($versionEvent.Comment)"
if ($versionEvent.Result -ne 'success') { throw 'File-version dispatcher did not succeed' }

$serviceEvent = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'servicestate' `
    -Parameters @{ name = 'winmgmt'; state = 'running' }
Write-Host "Service-state dispatcher result: $($serviceEvent.Result) $($serviceEvent.Comment)"
if ($serviceEvent.Result -ne 'success') { throw 'Service-state dispatcher did not succeed' }

$keyPath = 'HKCU:\RemoteScannerTests'
$valueName = 'RemoteScannerTestValue'
$fullPath = "$keyPath\$valueName"
if (Test-Path -LiteralPath $keyPath) { Remove-Item -LiteralPath $keyPath -Recurse -Force }
$null = New-Item -Path $keyPath -Force
try {
    $set = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'registrykeyvalueset' `
        -Parameters @{ name = "$keyPath\$valueName"; keytype = 'REG_SZ'; keyvalue = 'hello' }
    Write-Host "Registry set dispatcher result: $($set.Result) $($set.Comment)"
    if ($set.Result -ne 'success') { throw 'Registry set dispatcher did not succeed' }

    $read = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'registrykeyvalue' `
        -Parameters @{ name = "$keyPath\$valueName"; keytype = 'REG_SZ'; keyvalue = 'hello' }
    Write-Host "Registry read dispatcher result: $($read.Result) $($read.Comment)"
    if ($read.Result -ne 'success') { throw 'Registry read dispatcher did not succeed' }

    $delete = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'registrykeydeletevalue' `
        -Parameters @{ name = "$keyPath\$valueName" }
    Write-Host "Registry delete dispatcher result: $($delete.Result) $($delete.Comment)"
    if ($delete.Result -ne 'success') { throw 'Registry delete dispatcher did not succeed' }
    Write-Host 'Old-style registry dispatcher checks: success'
} finally {
    Remove-Item -LiteralPath $keyPath -Recurse -Force -ErrorAction SilentlyContinue
}
