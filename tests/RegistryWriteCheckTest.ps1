$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$keyPath = 'HKCU:\RemoteScannerTests'
$valueName = 'RemoteScannerTestValue'
if (Test-Path -LiteralPath $keyPath) { Remove-Item -LiteralPath $keyPath -Recurse -Force }
$null = New-Item -Path $keyPath -Force
try {
    $set = Invoke-BasicRegistrySetValueCheck -Computer $env:COMPUTERNAME -KeyPath $keyPath `
        -ValueName $valueName -Value 'hello' -KeyType 'REG_SZ'
    Write-Host "Registry set result: $($set.Result) $($set.Comment)"
    if ($set.Result -ne 'success') { throw 'Registry set did not succeed' }

    $key = Get-Item -LiteralPath $keyPath
    $actual = $key.GetValue($valueName)
    Write-Host "Registry value after set: $actual"
    if ($actual -ne 'hello') { throw 'Registry value was not set correctly' }

    $read = Invoke-BasicRegistryValueCheck -Computer $env:COMPUTERNAME -KeyPath $keyPath `
        -ValueName $valueName -Expected 'hello' -KeyType 'REG_SZ'
    Write-Host "Registry read result: $($read.Result) $($read.Comment)"
    if ($read.Result -ne 'success') { throw 'Registry read-back did not succeed' }

    $delete = Invoke-BasicRegistryDeleteValueCheck -Computer $env:COMPUTERNAME -KeyPath $keyPath -ValueName $valueName
    Write-Host "Registry delete result: $($delete.Result) $($delete.Comment)"
    if ($delete.Result -ne 'success') { throw 'Registry delete did not succeed' }

    $key = Get-Item -LiteralPath $keyPath
    if ($key.GetValueNames() -contains $valueName) { throw 'Registry value still exists' }
    Write-Host 'Registry value deleted: True'
} finally {
    Remove-Item -LiteralPath $keyPath -Recurse -Force -ErrorAction SilentlyContinue
}
