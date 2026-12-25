$ErrorActionPreference = 'Stop'
$dataFile = Join-Path $PSScriptRoot '..\data\gui_invert_test.xml'
Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\data\RemoteScanner.xml') -Destination $dataFile -Force
$result = . (Join-Path $PSScriptRoot '..\RemoteScanner.ps1') -DataFile $dataFile -NoRun
$form = $result | Where-Object { $_ -is [System.Windows.Forms.Form] } | Select-Object -First 1
if (-not $form) { throw 'No form returned' }
function Get-RemoteScannerControls {
    param([System.Windows.Forms.Control]$Parent)
    foreach ($control in $Parent.Controls) {
        $control
        Get-RemoteScannerControls -Parent $control
    }
}
$controls = @(Get-RemoteScannerControls -Parent $form)
$summaryGrid = $controls | Where-Object { $_.GetType().Name -eq 'DataGridView' } | Select-Object -First 1
$menuStrip = $controls | Where-Object { $_.GetType().Name -eq 'MenuStrip' } | Select-Object -First 1
$fileMenu = $menuStrip.Items | Where-Object { $_.Text -eq 'File' } | Select-Object -First 1
if ($summaryGrid.Rows.Count -lt 2) { throw 'Need at least two rows for invert test' }
function Write-RemoteScannerSelectionStates {
    param([string]$Label)
    foreach ($row in $summaryGrid.Rows) {
        if ($row.IsNewRow) { continue }
        $computer = [string]$row.Cells[1].Value
        $value = $row.Cells[0].Value
        $type = if ($null -eq $value) { 'null' } else { $value.GetType().FullName }
        $test = Test-RemoteScannerRowSelected -Row $row
        Write-Host "$Label $computer value=$value type=$type test=$test rowSelected=$($row.Selected)"
    }
}
$summaryGrid.Rows[0].Cells[0].Value = $true
Write-RemoteScannerSelectionStates 'Before invert:'
$invert = $fileMenu.DropDownItems | Where-Object { $_.Text -eq 'Invert Selection' } | Select-Object -First 1
$invert.PerformClick()
Write-RemoteScannerSelectionStates 'After invert:'

# Second scenario: no checkbox selections, with any automatic row highlight
# cleared before invoking Invert Selection.
foreach ($row in $summaryGrid.Rows) {
    if (-not $row.IsNewRow) { $row.Cells[0].Value = $false }
}
$summaryGrid.ClearSelection()
Write-RemoteScannerSelectionStates 'Before invert with no selection:'
$invert.PerformClick()
Write-RemoteScannerSelectionStates 'After invert with no selection:'

# Third scenario: empty table, add three selected machines, then invert.
$deleteAll = $fileMenu.DropDownItems | Where-Object { $_.Text -eq 'Delete All' } | Select-Object -First 1
$deleteAll.PerformClick()
$state = @{ DataFile = $dataFile; NoRun = $true }
$document = Load-ScannerData -Path $dataFile
$null = Add-RemoteScannerHostnames -Document $document `
    -Hostnames @('POI-PC', 'POI-LT', 'TEST-PC03') -Grid $summaryGrid -State $state
Write-RemoteScannerSelectionStates 'After adding three selected machines:'
$invert.PerformClick()
Write-RemoteScannerSelectionStates 'After invert with three selected machines:'
$form.Close()
