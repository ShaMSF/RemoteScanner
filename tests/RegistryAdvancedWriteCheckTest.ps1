$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$keyPath = 'HKCU:\RemoteScannerTests'
$dwordName = 'RemoteScannerTestDword'
$binaryName = 'RemoteScannerTestBinary'
if (Test-Path -LiteralPath $keyPath) { Remove-Item -LiteralPath $keyPath -Recurse -Force }
$null = New-Item -Path $keyPath -Force
try {
    $dword = Invoke-BasicRegistrySetValueCheck -Computer $env:COMPUTERNAME -KeyPath $keyPath `
        -ValueName $dwordName -Value '12345' -KeyType 'REG_DWORD'
    Write-Host "DWORD set result: $($dword.Result) $($dword.Comment)"
    if ($dword.Result -ne 'success') { throw 'DWORD set did not succeed' }
    $property = Get-ItemProperty -LiteralPath $keyPath -Name $dwordName
    Write-Host "DWORD value after set: $($property.$dwordName)"
    if ([uint32]$property.$dwordName -ne 12345) { throw 'DWORD value was not set correctly' }
    $dwordRead = Invoke-BasicRegistryValueCheck -Computer $env:COMPUTERNAME -KeyPath $keyPath `
        -ValueName $dwordName -Expected '12345' -KeyType 'REG_DWORD'
    Write-Host "DWORD read result: $($dwordRead.Result) $($dwordRead.Comment)"
    if ($dwordRead.Result -ne 'success') { throw 'DWORD read-back did not succeed' }

    $binary = Invoke-BasicRegistrySetValueCheck -Computer $env:COMPUTERNAME -KeyPath $keyPath `
        -ValueName $binaryName -Value '0102ff' -KeyType 'REG_BINARY'
    Write-Host "Binary set result: $($binary.Result) $($binary.Comment)"
    if ($binary.Result -ne 'success') { throw 'Binary set did not succeed' }
    $property = Get-ItemProperty -LiteralPath $keyPath -Name $binaryName
    $bytes = $property.$binaryName
    Write-Host "Binary value length after set: $($bytes.Length)"
    if ($bytes.Length -ne 3 -or $bytes[0] -ne 1 -or $bytes[1] -ne 2 -or $bytes[2] -ne 255) { throw 'Binary value was not set correctly' }
    $binaryRead = Invoke-BasicRegistryValueCheck -Computer $env:COMPUTERNAME -KeyPath $keyPath `
        -ValueName $binaryName -Expected '0102FF' -KeyType 'REG_BINARY'
    Write-Host "Binary read result: $($binaryRead.Result) $($binaryRead.Comment)"
    if ($binaryRead.Result -ne 'success') { throw 'Binary read-back did not succeed' }

    $deleteDword = Invoke-BasicRegistryDeleteValueCheck -Computer $env:COMPUTERNAME -KeyPath $keyPath -ValueName $dwordName
    $deleteBinary = Invoke-BasicRegistryDeleteValueCheck -Computer $env:COMPUTERNAME -KeyPath $keyPath -ValueName $binaryName
    Write-Host "DWORD delete result: $($deleteDword.Result); binary delete result: $($deleteBinary.Result)"
    if ($deleteDword.Result -ne 'success' -or $deleteBinary.Result -ne 'success') { throw 'Advanced registry delete did not succeed' }
    Write-Host 'Advanced registry writes and deletes: success'
} finally {
    Remove-Item -LiteralPath $keyPath -Recurse -Force -ErrorAction SilentlyContinue
}
