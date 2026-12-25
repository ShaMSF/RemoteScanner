$ErrorActionPreference = 'Stop'
$dataFile = Join-Path $PSScriptRoot '..\data\test_delete_scan_data.xml'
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
$grids = @($controls | Where-Object { $_.GetType().Name -eq 'DataGridView' })
$summaryGrid = $grids | Select-Object -First 1
$detailGrid = $grids | Select-Object -Skip 1 -First 1
$menuStrip = $controls | Where-Object { $_.GetType().Name -eq 'MenuStrip' } | Select-Object -First 1
$fileMenu = $menuStrip.Items | Where-Object { $_.Text -eq 'File' } | Select-Object -First 1
$items = @(Get-RemoteScannerMenuItems -Items $fileMenu.DropDownItems)
$clearItem = $items | Where-Object { $_.Text -eq 'Delete Scan Data (Keep Hosts)' } | Select-Object -First 1
if (-not $clearItem) { throw 'Delete Scan Data (Keep Hosts) menu item not found' }
$clearItem.PerformClick()
foreach ($row in $summaryGrid.Rows) {
    if ($row.IsNewRow) { continue }
    $computer = [string]$row.Cells[1].Value
    $selectedValue = $row.Cells[0].Value
    $selected = ($selectedValue -is [bool] -and $selectedValue) -or ([string]$selectedValue -eq 'True')
    $nonHostValues = @()
    for ($index = 2; $index -lt $summaryGrid.Columns.Count; $index++) {
        $value = [string]$row.Cells[$index].Value
        if ($value.Length -gt 0) { $nonHostValues += "column$index=$value" }
    }
    Write-Host "Grid host=$computer selected=$selected nonHostValues=$($nonHostValues -join ',')"
}
Write-Host "Detail rows after clear: $($detailGrid.Rows.Count)"
$document = Load-ScannerData -Path $dataFile
$objects = @($document.DocumentElement.SelectNodes('scan/object'))
Write-Host "Host objects remaining: $($objects.Count)"
foreach ($objectNode in $objects) {
    $computer = $objectNode.GetAttribute('name')
    $scanNodes = @($objectNode.SelectNodes('scan'))
    $events = @($objectNode.SelectNodes('scan/event'))
    $dataNodes = @($objectNode.SelectNodes('data'))
    Write-Host "XML host=$computer selected=$($objectNode.GetAttribute('selected')) childScanNodes=$($scanNodes.Count) events=$($events.Count) dataNodes=$($dataNodes.Count)"
}
$form.Close()
Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
