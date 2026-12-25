$ErrorActionPreference = 'Stop'
$dataFile = Join-Path $PSScriptRoot '..\data\gui_scan_parameter_test.xml'
Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
$result = . (Join-Path $PSScriptRoot '..\RemoteScanner.ps1') -DataFile $dataFile -NoRun
$form = $result | Where-Object { $_ -is [System.Windows.Forms.Form] } | Select-Object -First 1
$summary = Invoke-ScanForComputer -Computer POI-PC -CheckType fileexists `
    -Parameters @{ path = 'C:\Windows\System32\drivers\etc\hosts' } -DataFile $dataFile
Write-Host "Summary success points: $($summary['successpoints']) failure points: $($summary['failurepoints'])"
$document = Load-ScannerData -Path $dataFile
foreach ($event in $document.SelectNodes('//event[@verification="fileexists"]')) {
    Write-Host "XML event result=$($event.GetAttribute('result')) comment=$($event.GetAttribute('resultcomment'))"
}
$form.Close()
Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
