$ErrorActionPreference = 'Stop'
$dataFile = Join-Path $PSScriptRoot '..\data\gui_parameter_scan_test.xml'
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
if (-not $summaryGrid -or $summaryGrid.Rows.Count -eq 0) { throw 'No summary row found' }
$summaryGrid.Rows[0].Cells[0].Value = $true
$computer = [string]$summaryGrid.Rows[0].Cells[1].Value
$menuStrip = $controls | Where-Object { $_.GetType().Name -eq 'MenuStrip' } | Select-Object -First 1
$scanMenu = $menuStrip.Items | Where-Object { $_.Text -eq 'Scan' } | Select-Object -First 1
$items = @(Get-RemoteScannerMenuItems -Items $scanMenu.DropDownItems)
$checkItem = $items | Where-Object { $_.Text -eq 'File Exists - hosts' } | Select-Object -First 1
if (-not $checkItem) { throw 'File Exists - hosts menu item not found' }
$checkItem.PerformClick()
$toolStrip = $controls | Where-Object { $_.GetType().Name -eq 'ToolStrip' } | Select-Object -First 1
$start = $toolStrip.Items | Where-Object { $_.Text -eq 'Start Scan' } | Select-Object -First 1
if (-not $start) { throw 'No Start Scan button found' }
$start.PerformClick()
$document = Load-ScannerData -Path $dataFile
$objectNode = Find-ComputerObject -Document $document -Computer $computer
$summary = Get-ObjectSummary -ObjectNode $objectNode
Write-Host "Computer: $computer success=$($summary['successpoints']) failure=$($summary['failurepoints'])"
foreach ($event in $objectNode.SelectNodes('scan/event[@verification="fileexists"]')) {
    Write-Host "XML event result=$($event.GetAttribute('result')) comment=$($event.GetAttribute('resultcomment'))"
}
$form.Close()
Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
