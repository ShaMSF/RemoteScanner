$ErrorActionPreference = 'Stop'
$dataFile = Join-Path $PSScriptRoot '..\data\gui_selection_persistence_test.xml'
Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\data\RemoteScanner.xml') -Destination $dataFile -Force

function Get-RemoteScannerControls {
    param([System.Windows.Forms.Control]$Parent)
    foreach ($control in $Parent.Controls) {
        $control
        Get-RemoteScannerControls -Parent $control
    }
}
function Get-RemoteScannerGrid {
    param($Form)
    $controls = @(Get-RemoteScannerControls -Parent $Form)
    return $controls | Where-Object { $_.GetType().Name -eq 'DataGridView' } | Select-Object -First 1
}

$result1 = . (Join-Path $PSScriptRoot '..\RemoteScanner.ps1') -DataFile $dataFile -NoRun
$form1 = $result1 | Where-Object { $_ -is [System.Windows.Forms.Form] } | Select-Object -First 1
$grid1 = Get-RemoteScannerGrid -Form $form1
if ($grid1.Rows.Count -lt 1) { throw 'No computer row for persistence test' }
$grid1.Rows[0].Cells[0].Value = $true
$form1.Close()

$document = Load-ScannerData -Path $dataFile
$objectNode = $document.DocumentElement.SelectSingleNode('scan/object[1]')
Write-Host "Saved selection attribute: $($objectNode.GetAttribute('selected'))"

$result2 = . (Join-Path $PSScriptRoot '..\RemoteScanner.ps1') -DataFile $dataFile -NoRun
$form2 = $result2 | Where-Object { $_ -is [System.Windows.Forms.Form] } | Select-Object -First 1
$grid2 = Get-RemoteScannerGrid -Form $form2
foreach ($row in $grid2.Rows) {
    if ($row.IsNewRow) { continue }
    $computer = [string]$row.Cells[1].Value
    $value = $row.Cells[0].Value
    $test = Test-RemoteScannerRowSelected -Row $row
    Write-Host "Reopened $computer selection value=$value test=$test"
}
$form2.Close()
