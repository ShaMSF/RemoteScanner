$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$keyPath = 'HKCU:\SOFTWARE\RemoteScannerBlankTest'
$key = 'HKCU\SOFTWARE\RemoteScannerBlankTest'
if (Test-Path -LiteralPath $keyPath) { Remove-Item -LiteralPath $keyPath -Recurse -Force }
try {
    New-Item -Path $keyPath -Force | Out-Null
    New-ItemProperty -LiteralPath $keyPath -Name EmptyValue -Value '' -PropertyType String -Force | Out-Null
    $result = Invoke-RemoteScannerCheck -Computer POI-PC -Type registrykeyvalue `
        -Parameters @{ key = $key; value = 'EmptyValue'; keytype = 'REG_SZ' }
    Write-Host "Blank registry value: $($result['Result']) | $($result['Comment'])"
} finally {
    if (Test-Path -LiteralPath $keyPath) { Remove-Item -LiteralPath $keyPath -Recurse -Force }
}
