$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$rootKey = 'HKCU:\RemoteScannerTests'
$keyPath = "$rootKey\KeyOps"
$keyOnlyPath = "$rootKey\KeyOnly"
$valueName = 'TestValue'
$fullValuePath = "$keyPath\$valueName"
if (Test-Path -LiteralPath $rootKey) { Remove-Item -LiteralPath $rootKey -Recurse -Force }
try {
    $missingKey = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'registrykeyexists' `
        -Parameters @{ name = $keyPath }
    Write-Host "Missing key existence result: $($missingKey.Result) $($missingKey.Comment)"
    if ($missingKey.Result -ne 'failure') { throw 'Missing registry key did not fail' }

    $set = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'registrykeyset' `
        -Parameters @{ keypath = $keyPath; valuename = $valueName; keyvalue = 'hello-registry'; keytype = 'REG_SZ' }
    Write-Host "Registry key/value set result: $($set.Result) $($set.Comment)"
    if ($set.Result -ne 'success') { throw 'Registry key/value set did not succeed' }
    $property = Get-ItemProperty -LiteralPath $keyPath -Name $valueName -ErrorAction SilentlyContinue
    if ($null -eq $property -or $property.$valueName -ne 'hello-registry') { throw 'Registry value was not created correctly' }
    Write-Host 'Registry key and value created: True'

    $keyExists = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'registrykeyexists' `
        -Parameters @{ name = $keyPath }
    Write-Host "Existing key existence result: $($keyExists.Result) $($keyExists.Comment)"
    if ($keyExists.Result -ne 'success') { throw 'Existing registry key was not found' }

    $valueExists = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'registrykeyvalueexists' `
        -Parameters @{ name = $fullValuePath }
    Write-Host "Existing value existence result: $($valueExists.Result) $($valueExists.Comment)"
    if ($valueExists.Result -ne 'success') { throw 'Existing registry value was not found' }

    $missingValue = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'registrykeyvalueexists' `
        -Parameters @{ name = "$keyPath\MissingValue" }
    Write-Host "Missing value existence result: $($missingValue.Result) $($missingValue.Comment)"
    if ($missingValue.Result -ne 'failure') { throw 'Missing registry value did not fail' }

    $existingError = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'registrykeyexistserror' `
        -Parameters @{ name = $fullValuePath; errorifkeydoesnotexist = 'false' }
    Write-Host "Existing value error result: $($existingError.Result) $($existingError.Comment)"
    if ($existingError.Result -ne 'failure') { throw 'Existing value error check did not fail' }

    $missingError = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'registrykeyexistserror' `
        -Parameters @{ name = "$keyPath\MissingValue"; errorifkeydoesnotexist = 'false' }
    Write-Host "Missing value error result: $($missingError.Result) $($missingError.Comment)"
    if ($missingError.Result -ne 'success') { throw 'Missing value error check did not succeed' }

    $missingErrorTrue = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'registrykeyexistserror' `
        -Parameters @{ name = "$keyPath\MissingValue"; errorifkeydoesnotexist = 'true' }
    Write-Host "Missing value error-if-missing result: $($missingErrorTrue.Result) $($missingErrorTrue.Comment)"
    if ($missingErrorTrue.Result -ne 'failure') { throw 'Error-if-missing did not fail' }

    $deleteValue = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'registrykeydeletevalue' `
        -Parameters @{ name = $fullValuePath }
    Write-Host "Registry value delete result: $($deleteValue.Result) $($deleteValue.Comment)"
    if ($deleteValue.Result -ne 'success') { throw 'Registry value delete did not succeed' }
    $property = Get-ItemProperty -LiteralPath $keyPath -Name $valueName -ErrorAction SilentlyContinue
    if ($null -ne $property) { throw 'Registry value still exists' }

    $deleteKey = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'registrykeydelete' `
        -Parameters @{ name = $keyPath; includesubkeys = 'true' }
    Write-Host "Registry key delete result: $($deleteKey.Result) $($deleteKey.Comment)"
    if ($deleteKey.Result -ne 'success' -or (Test-Path -LiteralPath $keyPath)) { throw 'Registry key delete did not succeed' }
    $missingKeyAfterDelete = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'registrykeyexists' `
        -Parameters @{ name = $keyPath }
    Write-Host "Deleted key existence result: $($missingKeyAfterDelete.Result) $($missingKeyAfterDelete.Comment)"
    if ($missingKeyAfterDelete.Result -ne 'failure') { throw 'Deleted registry key still exists' }

    $keyOnly = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'registrykeyset' `
        -Parameters @{ name = $keyOnlyPath }
    Write-Host "Key-only create result: $($keyOnly.Result) $($keyOnly.Comment)"
    if ($keyOnly.Result -ne 'success' -or -not (Test-Path -LiteralPath $keyOnlyPath -PathType Container)) { throw 'Key-only creation did not succeed' }
    Write-Host 'Registry key and value lifecycle: success'
} finally {
    Remove-Item -LiteralPath $rootKey -Recurse -Force -ErrorAction SilentlyContinue
}
