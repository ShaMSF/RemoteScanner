$ErrorActionPreference = 'Stop'
$dataFile = Join-Path $PSScriptRoot '..\data\gui_ping_offline_test.xml'
Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\data\RemoteScanner.xml') -Destination $dataFile -Force
$result = . (Join-Path $PSScriptRoot '..\RemoteScanner.ps1') -DataFile $dataFile `
    -ConfigFile (Join-Path $PSScriptRoot '..\config\basic.xml') -NoRun
$form = $result | Where-Object { $_ -is [System.Windows.Forms.Form] } | Select-Object -First 1
if (-not $form) { throw 'No form returned' }
function Get-RemoteScannerControls {
    param([System.Windows.Forms.Control]$Parent)
    foreach ($control in $Parent.Controls) {
        $control
        Get-RemoteScannerControls -Parent $control
    }
}
function Get-RemoteScannerMenuItems {
    param([System.Windows.Forms.ToolStripItemCollection]$Items)
    foreach ($item in $Items) {
        $item
        if ($item.DropDownItems -and $item.DropDownItems.Count -gt 0) {
            Get-RemoteScannerMenuItems -Items $item.DropDownItems
        }
    }
}
$controls = @(Get-RemoteScannerControls -Parent $form)
$summaryGrid = $controls | Where-Object { $_.GetType().Name -eq 'DataGridView' } | Select-Object -First 1
$row = $null
foreach ($candidate in $summaryGrid.Rows) {
    if (-not $candidate.IsNewRow -and [string]$candidate.Cells[1].Value -ieq 'POI-LT') { $row = $candidate; break }
}
if (-not $row) { throw 'POI-LT summary row not found' }
$row.Cells[0].Value = $true
$menuStrip = $controls | Where-Object { $_.GetType().Name -eq 'MenuStrip' } | Select-Object -First 1
$scanMenu = $menuStrip.Items | Where-Object { $_.Text -eq 'Scan' } | Select-Object -First 1
$items = @(Get-RemoteScannerMenuItems -Items $scanMenu.DropDownItems)
$pingItem = $items | Where-Object { $_.Text -eq 'Ping' } | Select-Object -First 1
if (-not $pingItem) { throw 'Ping menu item not found' }
$pingItem.PerformClick()
$toolStrip = $controls | Where-Object { $_.GetType().Name -eq 'ToolStrip' } | Select-Object -First 1
$start = $toolStrip.Items | Where-Object { $_.Text -eq 'Start Scan' } | Select-Object -First 1
if (-not $start) { throw 'No Start Scan button found' }
$start.PerformClick()
$document = Load-ScannerData -Path $dataFile
$objectNode = Find-ComputerObject -Document $document -Computer 'POI-LT'
$summary = Get-ObjectSummary -ObjectNode $objectNode
Write-Host "Selection after offline ping: $($row.Cells[0].Value)"
Write-Host "Summary success=$($summary['successpoints']) failure=$($summary['failurepoints']) network=$($summary['networkstatus'])"
$form.Close()
Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
