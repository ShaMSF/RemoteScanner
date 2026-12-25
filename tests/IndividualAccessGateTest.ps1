$ErrorActionPreference = 'Stop'
$failureData = Join-Path $PSScriptRoot '..\data\test_individual_gate_failure.xml'
$successData = Join-Path $PSScriptRoot '..\data\test_individual_gate_success.xml'
Remove-Item -LiteralPath $failureData, $successData -Force -ErrorAction SilentlyContinue
$result = . (Join-Path $PSScriptRoot '..\RemoteScanner.ps1') -DataFile $failureData -NoRun
$form = $result | Where-Object { $_ -is [System.Windows.Forms.Form] } | Select-Object -First 1
if ($form) { $form.Close() }
$script:ScanCalls = 0

function Invoke-RemoteScannerAccessPrecheck {
    param($Computer)
    return New-BasicCheckEvent -Result 'failure' -Verification 'remoteaccess' `
        -Name 'C$ access' -Comment 'Fake access failure'
}
function Invoke-ScanChecks {
    param($Computer, [string]$CheckType, [hashtable]$Parameters)
    $script:ScanCalls++
    return New-BasicCheckEvent -Result 'success' -Verification $CheckType `
        -Name 'Should not run' -Comment 'Should not run'
}
$summary = Invoke-ScanForComputer -Computer POI-PC -CheckType fileexists `
    -DataFile $failureData -Parameters @{ path = 'C:\Windows' }
Write-Host "Access failure: actual scan calls=$script:ScanCalls success=$($summary['successpoints']) failure=$($summary['failurepoints'])"
$document = Load-ScannerData -Path $failureData
$objectNode = Find-ComputerObject -Document $document -Computer POI-PC
$events = @($objectNode.SelectNodes('scan/event') | Where-Object {
    $_.GetAttribute('verification') -notin @('variable', 'quit')
})
Write-Host "Access failure events: $($events.GetAttribute('verification') -join ',')"

function Invoke-RemoteScannerAccessPrecheck {
    param($Computer)
    return @()
}
$script:ScanCalls = 0
$summary = Invoke-ScanForComputer -Computer POI-PC -CheckType fileexists `
    -DataFile $successData -Parameters @{ path = 'C:\Windows' }
Write-Host "Access success: actual scan calls=$script:ScanCalls success=$($summary['successpoints']) failure=$($summary['failurepoints'])"
Remove-Item -LiteralPath $failureData, $successData -Force -ErrorAction SilentlyContinue
