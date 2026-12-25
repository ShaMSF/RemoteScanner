$ErrorActionPreference = 'Stop'
$dataFile = Join-Path $PSScriptRoot '..\data\gui_copy_sequence_test.xml'
Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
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
function Write-RemoteScannerStates {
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
$deleteAll = $fileMenu.DropDownItems | Where-Object { $_.Text -eq 'Delete All' } | Select-Object -First 1
$deleteAll.PerformClick()
$state = @{ DataFile = $dataFile; NoRun = $true }
$document = Load-ScannerData -Path $dataFile
$null = Add-RemoteScannerHostnames -Document $document `
    -Hostnames @('POI-PC', 'POI-LT', 'TEST-PC03') -Grid $summaryGrid -State $state
Write-RemoteScannerStates 'After adding three:'
$invert = $fileMenu.DropDownItems | Where-Object { $_.Text -eq 'Invert Selection' } | Select-Object -First 1
$invert.PerformClick()
Write-RemoteScannerStates 'After invert:'

$selected = @()
$index = 0
foreach ($row in $summaryGrid.Rows) {
    if ($row.IsNewRow) { continue }
    $computer = [string]$row.Cells[1].Value
    if ($index -lt 2) {
        $row.Cells[0].Value = $true
        $selected += $computer
        $index++
    } else {
        $row.Cells[0].Value = $false
    }
}
Write-RemoteScannerStates 'After checking first two:'
$copyHostname = $fileMenu.DropDownItems | Where-Object { $_.Text -eq 'Copy Selected Hostname' } | Select-Object -First 1
[System.Windows.Forms.Clipboard]::SetText('__NO_COPY__')
$copyHostname.PerformClick()
try {
    $clip = [System.Windows.Forms.Clipboard]::GetText()
    Write-Host "Copy Selected Hostname clipboard: $clip"
} catch { Write-Host "Copy Selected Hostname error: $($_.Exception.Message)" }
$copyRows = $fileMenu.DropDownItems | Where-Object { $_.Text -eq 'Copy Selected Rows' } | Select-Object -First 1
[System.Windows.Forms.Clipboard]::SetText('__NO_COPY__')
$copyRows.PerformClick()
try {
    $clip = [System.Windows.Forms.Clipboard]::GetText()
    foreach ($computer in $selected) {
        Write-Host "Copy Selected Rows contains $computer : $($clip.Contains($computer))"
    }
} catch { Write-Host "Copy Selected Rows error: $($_.Exception.Message)" }
$form.Close()
Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
