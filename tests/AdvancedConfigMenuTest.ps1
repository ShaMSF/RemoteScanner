$ErrorActionPreference = 'Continue'
$dataFile = Join-Path $PSScriptRoot '..\data\gui_advanced_config_test.xml'
Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
$result = . (Join-Path $PSScriptRoot '..\RemoteScanner.ps1') -DataFile $dataFile `
    -ConfigFile (Join-Path $PSScriptRoot '..\config\basic.xml') -NoRun
$initialForm = $result | Where-Object { $_ -is [System.Windows.Forms.Form] } | Select-Object -First 1
if ($initialForm) { $initialForm.Close() }
$state = @{ StopRequested = $false }
$formResult = Show-RemoteScannerGui -DataFile $dataFile `
    -ConfigFile (Join-Path $PSScriptRoot '..\config\basic.xml') -NoRun -State $state
$form = $formResult | Where-Object { $_ -is [System.Windows.Forms.Form] } | Select-Object -First 1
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
$names = @('File Exists - hosts', 'Windows Product Name', 'Notepad Running', 'Windows Management Instrumentation State', 'Remote Hostname')
foreach ($name in $names) {
    $item = $items | Where-Object { $_.Text -eq $name } | Select-Object -First 1
    if (-not $item) { Write-Host "${name}: NOT FOUND"; continue }
    $tag = $item.Tag
    $parameters = if ($tag -is [hashtable] -and $tag.ContainsKey('Parameters')) { $tag['Parameters'] | ConvertTo-Json -Compress -Depth 3 } else { '' }
    Write-Host "${name}: type=$($tag['Type']) parameters=$parameters"
}
$item = $items | Where-Object { $_.Text -eq 'Remote Hostname' } | Select-Object -First 1
if ($item) {
    try { $item.PerformClick() } catch { }
    Write-Host "GUI selected=$($state.SelectedCheck) command=$($state.SelectedParameters['command'])"
}
$form.Close()
Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
