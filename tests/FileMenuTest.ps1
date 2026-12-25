$ErrorActionPreference = 'Stop'
$dataFile = Join-Path $PSScriptRoot '..\data\gui_file_menu_test.xml'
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
$summaryGrid = $controls | Where-Object { $_.GetType().Name -eq 'DataGridView' } |
    Select-Object -First 1
$menuStrip = $controls | Where-Object { $_.GetType().Name -eq 'MenuStrip' } |
    Select-Object -First 1
$fileMenu = $menuStrip.Items | Where-Object { $_.Text -eq 'File' } | Select-Object -First 1
$labels = @($fileMenu.DropDownItems | ForEach-Object { $_.Text })
Write-Host "File menu items: $($labels -join ' | ')"

# Existing rows must keep their current selection values when new machines
# are appended. Set one selected and one unselected row as test fixtures.
foreach ($row in $summaryGrid.Rows) {
    if ($row.IsNewRow) { continue }
    $computer = [string]$row.Cells[1].Value
    if ($computer -eq 'POI-PC') { $row.Cells[0].Value = $true }
    if ($computer -eq 'POI-LT') { $row.Cells[0].Value = $false }
}
$duplicateState = @{ DataFile = $dataFile; NoRun = $true }
$duplicateDocument = Load-ScannerData -Path $dataFile
$null = Add-RemoteScannerHostnames -Document $duplicateDocument `
    -Hostnames @('POI-PC') -Grid $summaryGrid -State $duplicateState
foreach ($row in $summaryGrid.Rows) {
    if ($row.IsNewRow) { continue }
    $computer = [string]$row.Cells[1].Value
    if ($computer -eq 'POI-PC') {
        Write-Host "POI-PC selection after duplicate add: $($row.Cells[0].Value)"
    }
}
$names = @(Read-RemoteScannerHostnames -Text "TEST-PC01, TEST-PC02`n# comment`nTEST-PC03")
Write-Host "Parsed hostnames: $($names -join ', ')"
$state = @{ DataFile = $dataFile; NoRun = $true }
$document = Load-ScannerData -Path $dataFile
$added = Add-RemoteScannerHostnames -Document $document -Hostnames $names `
    -Grid $summaryGrid -State $state
Write-Host "Added: $added; summary rows now: $($summaryGrid.Rows.Count)"
$selectionStates = @()
foreach ($row in $summaryGrid.Rows) {
    if ($row.IsNewRow) { continue }
    $computer = [string]$row.Cells[1].Value
    if ($computer -match '^(POI-PC|POI-LT|TEST-PC)') {
        $selectionStates += "$computer=$($row.Cells[0].Value)"
    }
}
Write-Host "New machine selection states: $($selectionStates -join ', ')"
foreach ($row in $summaryGrid.Rows) {
    if (-not $row.IsNewRow) { $row.Cells[0].Value = $false }
}

if ($summaryGrid.Rows.Count -gt 0) { $summaryGrid.Rows[0].Cells[0].Value = $true }
$copyAllHostname = $fileMenu.DropDownItems | Where-Object { $_.Text -eq 'Copy All Hostname' } | Select-Object -First 1
$copyAllHostname.PerformClick()
try {
    $clip = [System.Windows.Forms.Clipboard]::GetText()
    Write-Host "Copy All Hostname menu clipboard: $clip"
} catch { Write-Host "Copy All Hostname menu error: $($_.Exception.Message)" }
$copySelectedRows = $fileMenu.DropDownItems | Where-Object { $_.Text -eq 'Copy Selected Rows' } | Select-Object -First 1
$copySelectedRows.PerformClick()
try {
    $clip = [System.Windows.Forms.Clipboard]::GetText()
    Write-Host "Copy Selected Rows menu: contains POI-PC=$($clip.Contains('POI-PC')); contains POI-LT=$($clip.Contains('POI-LT'))"
} catch { Write-Host "Copy Selected Rows menu error: $($_.Exception.Message)" }
try {
    $copied = Copy-RemoteScannerSelection -Grid $summaryGrid
    $clip = [System.Windows.Forms.Clipboard]::GetText()
    Write-Host "Copy selection result: $copied; clipboard: $clip"
} catch { Write-Host "Copy selection error: $($_.Exception.Message)" }
try {
    $copied = Copy-RemoteScannerAllRows -Grid $summaryGrid
    $clip = [System.Windows.Forms.Clipboard]::GetText()
    Write-Host "Copy all result: $copied; clipboard length: $($clip.Length)"
} catch { Write-Host "Copy all error: $($_.Exception.Message)" }

$deleteUnselected = $fileMenu.DropDownItems | Where-Object { $_.Text -eq 'Delete Unselected' } | Select-Object -First 1
$deleteUnselected.PerformClick()
Write-Host "Rows after Delete Unselected menu: $($summaryGrid.Rows.Count)"
$checkDocument = Load-ScannerData -Path $dataFile
$remaining = @($checkDocument.SelectNodes('/scanner/scan/object') |
    ForEach-Object { $_.GetAttribute('name') })
Write-Host "Objects after Delete Unselected: $($remaining -join ', ')"
$deleteAll = $fileMenu.DropDownItems | Where-Object { $_.Text -eq 'Delete All' } | Select-Object -First 1
$deleteAll.PerformClick()
Write-Host "Rows after Delete All: $($summaryGrid.Rows.Count)"
$checkDocument = Load-ScannerData -Path $dataFile
$objects = @($checkDocument.SelectNodes('/scanner/scan/object'))
Write-Host "Objects after Delete All: $($objects.Count)"
$state = @{ DataFile = $dataFile; NoRun = $true }
$added = Add-RemoteScannerHostnames -Document $checkDocument -Hostnames @('POI-LT') `
    -Grid $summaryGrid -State $state
$checkDocument = Load-ScannerData -Path $dataFile
$names = @($checkDocument.SelectNodes('/scanner/scan/object') |
    ForEach-Object { $_.GetAttribute('name') })
Write-Host "Added: $added; objects after adding POI-LT: $($names -join ', ')"

# Test Unselect All and Delete Selected through their actual menu items.
if ($summaryGrid.Rows.Count -gt 0) { $summaryGrid.Rows[0].Cells[0].Value = $true }
$unselectAll = $fileMenu.DropDownItems | Where-Object { $_.Text -eq 'Unselect All' } | Select-Object -First 1
$unselectAll.PerformClick()
$selectedAfterUnselect = 0
foreach ($row in $summaryGrid.Rows) {
    if (-not $row.IsNewRow -and (Test-RemoteScannerRowSelected -Row $row)) { $selectedAfterUnselect++ }
}
Write-Host "Selected rows after Unselect All: $selectedAfterUnselect"
if ($summaryGrid.Rows.Count -gt 0) { $summaryGrid.Rows[0].Cells[0].Value = $true }
$deleteSelected = $fileMenu.DropDownItems | Where-Object { $_.Text -eq 'Delete Selected' } | Select-Object -First 1
$deleteSelected.PerformClick()
Write-Host "Rows after Delete Selected: $($summaryGrid.Rows.Count)"
$checkDocument = Load-ScannerData -Path $dataFile
$objects = @($checkDocument.SelectNodes('/scanner/scan/object'))
Write-Host "Objects after Delete Selected: $($objects.Count)"
$saveAs = $fileMenu.DropDownItems | Where-Object { $_.Text -eq 'Save As...' } | Select-Object -First 1
$saveAs.PerformClick()
$saveAsPath = $dataFile + '.saveas.xml'
Write-Host "Save As file exists: $(Test-Path -LiteralPath $saveAsPath)"
$invalidPath = Join-Path $PSScriptRoot '..\data\gui_invalid.txt'
Set-Content -LiteralPath $invalidPath -Value 'POI-PC\nPOI-LT'
try {
    $null = Load-ScannerData -Path $invalidPath
    Write-Host 'Invalid XML was not caught'
} catch {
    Write-Host "Caught invalid XML: $($_.Exception.Message)"
}
$form.Close()
Remove-Item -LiteralPath $saveAsPath, $invalidPath -Force -ErrorAction SilentlyContinue
