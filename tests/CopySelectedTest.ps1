$ErrorActionPreference = 'Stop'
$dataFile = Join-Path $PSScriptRoot '..\data\gui_copy_selected_test.xml'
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
if ($summaryGrid.Rows.Count -lt 1) { throw 'No rows for copy test' }
$computer = [string]$summaryGrid.Rows[0].Cells[1].Value
$summaryGrid.Rows[0].Cells[0].Value = $true
$copyHostname = $fileMenu.DropDownItems | Where-Object { $_.Text -eq 'Copy Selected Hostname' } | Select-Object -First 1
$copyHostname.PerformClick()
try {
    $clip = [System.Windows.Forms.Clipboard]::GetText()
    Write-Host "Copy Selected Hostname with checkbox: clipboard=$clip"
} catch { Write-Host "Copy Selected Hostname error: $($_.Exception.Message)" }
$copyRows = $fileMenu.DropDownItems | Where-Object { $_.Text -eq 'Copy Selected Rows' } | Select-Object -First 1
$copyRows.PerformClick()
try {
    $clip = [System.Windows.Forms.Clipboard]::GetText()
    Write-Host "Copy Selected Rows with checkbox: length=$($clip.Length) containsComputer=$($clip.Contains($computer))"
} catch { Write-Host "Copy Selected Rows error: $($_.Exception.Message)" }

# Highlight-only case: no Selection checkbox value. A highlighted row alone
# must not be copied, so clear the clipboard before invoking the commands.
$summaryGrid.Rows[0].Cells[0].Value = $false
$summaryGrid.Rows[0].Selected = $true
[System.Windows.Forms.Clipboard]::SetText('__NO_COPY__')
$copyHostname.PerformClick()
try {
    $clip = [System.Windows.Forms.Clipboard]::GetText()
    Write-Host "Copy Selected Hostname with highlight only: clipboardUnchanged=$($clip -eq '__NO_COPY__')"
} catch { Write-Host "Copy Selected Hostname highlight error: $($_.Exception.Message)" }
$copyRows.PerformClick()
try {
    $clip = [System.Windows.Forms.Clipboard]::GetText()
    Write-Host "Copy Selected Rows with highlight only: clipboardUnchanged=$($clip -eq '__NO_COPY__')"
} catch { Write-Host "Copy Selected Rows highlight error: $($_.Exception.Message)" }
$form.Close()
Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
