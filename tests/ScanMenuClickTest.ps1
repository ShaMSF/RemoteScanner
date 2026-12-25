$ErrorActionPreference = 'Continue'
$dataFile = Join-Path $PSScriptRoot '..\data\gui_scan_menu_click_test.xml'
Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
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
$menuStrip = $controls | Where-Object { $_.GetType().Name -eq 'MenuStrip' } | Select-Object -First 1
$scanMenu = $menuStrip.Items | Where-Object { $_.Text -eq 'Scan' } | Select-Object -First 1
$items = @(Get-RemoteScannerMenuItems -Items $scanMenu.DropDownItems)
foreach ($item in $items) {
    if ($item.DropDownItems -and $item.DropDownItems.Count -gt 0) { continue }
    try {
        $item.PerformClick()
        Write-Host "$($item.Text): click OK"
    } catch {
        Write-Host "$($item.Text): ERROR: $($_.Exception.InnerException)"
    }
}
$form.Close()
Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
