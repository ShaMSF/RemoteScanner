$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\Gui.ps1')
$customPath = Join-Path $PSScriptRoot '..\data\test_custom_editor.xml'
Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\config\custom_checks.xml') -Destination $customPath -Force
$state = @{ NoRun = $true; ConfigStamps = @{}; ConfigErrors = @{} }
function Get-EditorControls {
    param([System.Windows.Forms.Control]$Parent)
    foreach ($control in $Parent.Controls) {
        $control
        Get-EditorControls -Parent $control
    }
}
function Get-EditorParts {
    param([System.Windows.Forms.Form]$Editor)
    $controls = @(Get-EditorControls -Parent $Editor)
    $grid = $controls | Where-Object { $_.Name -eq 'CustomChecksGrid' } | Select-Object -First 1
    $buttons = @($controls | Where-Object { $_ -is [System.Windows.Forms.Button] })
    return @{ Grid = $grid; Buttons = $buttons }
}

$editorResult = @(Show-RemoteScannerCustomChecksEditor -Path $customPath -State $state -NoRun)
$editor = $editorResult | Where-Object { $_ -is [System.Windows.Forms.Form] } | Select-Object -First 1
if (-not $editor) { throw 'No editor form returned' }
$editor.Show()
$parts = Get-EditorParts -Editor $editor
$grid = $parts.Grid
$countDocument = New-Object System.Xml.XmlDocument
$countDocument.Load($customPath)
$expectedCount = @($countDocument.SelectNodes('//check')).Count
Write-Host "Editor rows loaded: $($grid.Rows.Count) expected: $expectedCount"
$firstRow = $null
foreach ($row in $grid.Rows) {
    if (-not $row.IsNewRow -and [string]$row.Cells[1].Value -eq 'File Exists - hosts') { $firstRow = $row; break }
}
if (-not $firstRow) { throw 'Original file check row not found' }
$firstRow.Cells[1].Value = 'Custom Temp Folder Check'
$firstRow.Cells[2].Value = 'folderexists'
$firstRow.Cells[3].Value = 'Custom folder check'
$firstRow.Cells[4].Value = 'path=C:\Windows\Temp'
$save = $parts.Buttons | Where-Object { $_.Text -eq 'Save XML' } | Select-Object -First 1
$save.PerformClick()
$document = New-Object System.Xml.XmlDocument
$document.Load($customPath)
$edited = $document.SelectSingleNode('//check[@name="Custom Temp Folder Check"]')
Write-Host "Edited check saved: $(if ($edited) { 'True' } else { 'False' }) type=$($edited.GetAttribute('type')) path=$($edited.GetAttribute('path')) description=$($edited.GetAttribute('description'))"

$editorResult2 = @(Show-RemoteScannerCustomChecksEditor -Path $customPath -State $state -NoRun)
$editor2 = $editorResult2 | Where-Object { $_ -is [System.Windows.Forms.Form] } | Select-Object -First 1
if (-not $editor2) { throw 'No second editor form returned' }
$editor2.Show()
$parts2 = Get-EditorParts -Editor $editor2
$add = $parts2.Buttons | Where-Object { $_.Text -eq 'Add Check' } | Select-Object -First 1
$add.PerformClick()
$newRow = $null
foreach ($row in $parts2.Grid.Rows) {
    if (-not $row.IsNewRow -and [string]$row.Cells[1].Value -eq 'New Custom Check') { $newRow = $row; break }
}
if (-not $newRow) { throw 'New check row was not added' }
$newRow.Cells[1].Value = 'Custom Windows Folder'
$newRow.Cells[2].Value = 'folderexists'
$newRow.Cells[3].Value = 'Custom Windows folder'
$newRow.Cells[4].Value = 'path=C:\Windows'
$save2 = $parts2.Buttons | Where-Object { $_.Text -eq 'Save XML' } | Select-Object -First 1
$save2.PerformClick()
$document2 = New-Object System.Xml.XmlDocument
$document2.Load($customPath)
$added = $document2.SelectSingleNode('//check[@name="Custom Windows Folder"]')
Write-Host "Added check saved: $(if ($added) { 'True' } else { 'False' }) type=$($added.GetAttribute('type')) path=$($added.GetAttribute('path'))"
Remove-Item -LiteralPath $customPath -Force -ErrorAction SilentlyContinue
