$ErrorActionPreference = 'Stop'
$dataFile = Join-Path $PSScriptRoot '..\data\test_all_pipeline.xml'
Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
$result = . (Join-Path $PSScriptRoot '..\RemoteScanner.ps1') -DataFile $dataFile -NoRun
$form = $result | Where-Object { $_ -is [System.Windows.Forms.Form] } | Select-Object -First 1
if ($form) { $form.Close() }

function Invoke-RemoteScannerCheck {
    param($Computer, [string]$Type, [hashtable]$Parameters)
    $script:CalledTypes += $Type
    if ($Type -eq 'ping') {
        return New-BasicCheckEvent -Result 'success' -Verification 'pingcomputer' `
            -Name 'On-line' -Comment 'Fake ping success' -Variables @{ networkstatus = 'On-line' }
    }
    if ($Type -eq 'wmi') {
        return New-BasicCheckEvent -Result 'failure' -Verification 'connecttowmi' `
            -Name 'Authentication' -Comment 'Fake authentication failure'
    }
    return New-BasicCheckEvent -Result 'success' -Verification $Type `
        -Name 'Should not run' -Comment 'Should not run'
}
$script:CalledTypes = @()
$events = @(Invoke-ScanChecks -Computer 'FAKE' -CheckType all)
Write-Host "Auth failure called types: $($script:CalledTypes -join ',')"
Write-Host "Auth failure event count: $($events.Count)"

function Invoke-RemoteScannerCheck {
    param($Computer, [string]$Type, [hashtable]$Parameters)
    $script:CalledTypes += $Type
    if ($Type -eq 'ping') {
        return New-BasicCheckEvent -Result 'failure' -Verification 'pingcomputer' `
            -Name 'Unreachable' -Comment 'Fake offline failure'
    }
    return New-BasicCheckEvent -Result 'success' -Verification $Type `
        -Name 'Should not run' -Comment 'Should not run'
}
$script:CalledTypes = @()
$events = @(Invoke-ScanChecks -Computer 'FAKE' -CheckType all)
Write-Host "Offline called types: $($script:CalledTypes -join ',')"
Write-Host "Offline event count: $($events.Count)"

function Invoke-RemoteScannerCheck {
    param($Computer, [string]$Type, [hashtable]$Parameters)
    $script:CalledTypes += $Type
    return New-BasicCheckEvent -Result 'success' -Verification $Type `
        -Name 'Fake success' -Comment 'Fake success'
}
$script:CalledTypes = @()
$events = @(Invoke-ScanChecks -Computer 'FAKE' -CheckType all)
Write-Host "All-success called types: $($script:CalledTypes -join ',')"
Write-Host "All-success event count: $($events.Count)"
Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
