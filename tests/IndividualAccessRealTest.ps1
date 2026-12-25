$ErrorActionPreference = 'Continue'
$dataFile = Join-Path $PSScriptRoot '..\data\test_individual_access_real.xml'
Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
$result = . (Join-Path $PSScriptRoot '..\RemoteScanner.ps1') -DataFile $dataFile -NoRun
$form = $result | Where-Object { $_ -is [System.Windows.Forms.Form] } | Select-Object -First 1
if ($form) { $form.Close() }
$summary = Invoke-ScanForComputer -Computer POI-PC -CheckType fileexists `
    -DataFile $dataFile -Parameters @{ path = 'C:\Windows\System32\drivers\etc\hosts' }
$summary | ConvertTo-Json -Depth 5
$document = Load-ScannerData -Path $dataFile
$objectNode = Find-ComputerObject -Document $document -Computer POI-PC
$events = @($objectNode.SelectNodes('scan/event') | Where-Object {
    $_.GetAttribute('verification') -notin @('variable', 'quit')
})
foreach ($event in $events) {
    Write-Host "Real event: $($event.GetAttribute('result')) $($event.GetAttribute('verification')) | $($event.GetAttribute('resultcomment'))"
}
Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
