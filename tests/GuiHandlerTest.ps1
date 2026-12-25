$ErrorActionPreference = 'Stop'
$dataFile = Join-Path $PSScriptRoot '..\data\gui_handler_test.xml'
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
if (-not $summaryGrid) { throw 'No summary grid found' }
Write-Host "Summary rows: $($summaryGrid.Rows.Count)"
if ($summaryGrid.Rows.Count -gt 0) { $summaryGrid.Rows[0].Cells[0].Value = $true }
$toolStrip = $controls | Where-Object { $_.GetType().Name -eq 'ToolStrip' } |
    Select-Object -First 1
$start = $toolStrip.Items | Where-Object { $_.Text -eq 'Start Scan' } |
    Select-Object -First 1
if (-not $start) { throw 'No Start Scan button found' }
$start.PerformClick()
$document = Load-ScannerData -Path $dataFile
$objectNode = Find-ComputerObject -Document $document -Computer 'Poi-PC'
$summary = Get-ObjectSummary -ObjectNode $objectNode
$summary | ConvertTo-Json -Depth 5
Write-Host "Selection after successful scan: $($summaryGrid.Rows[0].Cells[0].Value)"
$computer = [string]$summaryGrid.Rows[0].Cells[1].Value
$summary['failurepoints'] = '1'
Update-RemoteScannerSummaryRow -Grid $summaryGrid -Computer $computer -Summary $summary
Write-Host "Selection with failurepoints=1: $($summaryGrid.Rows[0].Cells[0].Value)"
$summary['failurepoints'] = '0'
Update-RemoteScannerSummaryRow -Grid $summaryGrid -Computer $computer -Summary $summary
$form.Close()
