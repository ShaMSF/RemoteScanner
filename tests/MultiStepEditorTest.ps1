$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\Gui.ps1')
$customPath = Join-Path $PSScriptRoot '..\data\test_multistep_editor.xml'
Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\config\custom_checks.template.xml') -Destination $customPath -Force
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
$targetRow = $null
foreach ($row in $parts.Grid.Rows) {
    if (-not $row.IsNewRow -and [string]$row.Cells[1].Value -eq 'Windows Health Multi-Step') { $targetRow = $row; break }
}
if (-not $targetRow) { throw 'Multi-step editor row not found' }
$targetRow.Cells[3].Value = 'Edited multi-step description'
$save = $parts.Buttons | Where-Object { $_.Text -eq 'Save XML' } | Select-Object -First 1
$save.PerformClick()
$document = New-Object System.Xml.XmlDocument
$document.Load($customPath)
$check = $document.SelectSingleNode('//check[@name="Windows Health Multi-Step"]')
$steps = @($check.SelectNodes('steps/step'))
$refs = @($steps | ForEach-Object { $_.GetAttribute('ref') })
$fileRefPreserved = $refs -contains 'File Exists - hosts'
$registryRefPreserved = $refs -contains 'Windows Product Name'
$pingRefPreserved = $refs -contains 'Ping'
$wmiRefPreserved = $refs -contains 'CIM/WMI Connection'
Write-Host "Multi-step editor row found: True"
Write-Host "Multi-step steps preserved after save: $([bool]($steps.Count -eq 4))"
Write-Host "Reusable refs preserved: $([bool]($fileRefPreserved -and $registryRefPreserved -and $pingRefPreserved -and $wmiRefPreserved))"
if ($steps.Count -ne 4 -or -not $fileRefPreserved -or -not $registryRefPreserved -or -not $pingRefPreserved -or -not $wmiRefPreserved) { throw 'Multi-step steps were not preserved' }
$editor.Close()
Remove-Item -LiteralPath $customPath -Force -ErrorAction SilentlyContinue
