$ErrorActionPreference = 'Stop'
$configFolder = Join-Path $PSScriptRoot '..\data\test_configs'
$dataFile = Join-Path $PSScriptRoot '..\data\test_config_menu_data.xml'
New-Item -ItemType Directory -Path $configFolder -Force | Out-Null
Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\config\basic.xml') -Destination (Join-Path $configFolder 'basic.xml') -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\config\custom_checks.xml') -Destination (Join-Path $configFolder 'custom_checks.xml') -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\data\RemoteScanner.xml') -Destination $dataFile -Force
$result = . (Join-Path $PSScriptRoot '..\RemoteScanner.ps1') -DataFile $dataFile `
    -ConfigFile (Join-Path $configFolder 'basic.xml') -NoRun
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
$menuStrip = $controls | Where-Object { $_.GetType().Name -eq 'MenuStrip' } | Select-Object -First 1
$fileMenu = $menuStrip.Items | Where-Object { $_.Text -eq 'File' } | Select-Object -First 1
$preferencesMenu = $menuStrip.Items | Where-Object { $_.Text -eq 'Preferences' } | Select-Object -First 1
$scanMenu = $menuStrip.Items | Where-Object { $_.Text -eq 'Scan' } | Select-Object -First 1
$fileTexts = @($fileMenu.DropDownItems | ForEach-Object { $_.Text })
$preferenceTexts = @($preferencesMenu.DropDownItems | ForEach-Object { $_.Text })
$scanTexts = @($scanMenu.DropDownItems | ForEach-Object { $_.Text })
Write-Host "File Open Config present: $($fileTexts -contains 'Open Config File...')"
Write-Host "Preferences items: $($preferenceTexts -join ' | ')"
$concurrencyIndex = -1
for ($preferenceIndex = 0; $preferenceIndex -lt $preferencesMenu.DropDownItems.Count; $preferenceIndex++) {
    if ($preferencesMenu.DropDownItems[$preferenceIndex].Text -eq 'Concurrency...') {
        $concurrencyIndex = $preferenceIndex
        break
    }
}
$separatorBeforeConcurrency = $false
if ($concurrencyIndex -gt 0) {
    $separatorBeforeConcurrency = $preferencesMenu.DropDownItems[$concurrencyIndex - 1] -is [System.Windows.Forms.ToolStripSeparator]
}
Write-Host "Separator before Concurrency: $separatorBeforeConcurrency"
Write-Host "Scan top-level items: $($scanTexts -join ' | ')"
$topLevelAllBasic = @($scanMenu.DropDownItems | Where-Object { $_.Text -eq 'All Basic Checks' }).Count
$basicGroup = $scanMenu.DropDownItems | Where-Object { $_.Text -eq 'Basic Remote Checks' } | Select-Object -First 1
$insideAllBasic = 0
if ($basicGroup) {
    $insideAllBasic = @($basicGroup.DropDownItems | Where-Object { $_.Text -eq 'All Basic Checks' }).Count
}
Write-Host "Top-level All Basic Checks entries: $topLevelAllBasic"
Write-Host "All Basic Checks entries inside Basic Remote Checks: $insideAllBasic"
$customChecksMenu = $preferencesMenu.DropDownItems | Where-Object { $_.Text -eq 'Edit Custom Checks' } | Select-Object -First 1
if ($customChecksMenu) { $customChecksMenu.PerformClick() }
$editorForm = [System.Windows.Forms.Application]::OpenForms |
    Where-Object { $_.Text -eq 'Custom Checks Editor' } | Select-Object -First 1
Write-Host "Custom Checks editor opened from Preferences: $(if ($editorForm) { 'True' } else { 'False' })"
if ($editorForm) { $editorForm.Close() }

$customPath = Join-Path $configFolder 'custom_checks.xml'
Set-Content -LiteralPath $customPath -Value '<scanner><groups><group></scanner>' -NoNewline
Start-Sleep -Seconds 1
$preferencesMenu.PerformClick()
Start-Sleep -Seconds 1
$document = New-Object System.Xml.XmlDocument
$document.Load((Join-Path $PSScriptRoot '..\config\custom_checks.xml'))
$group = $document.SelectSingleNode('//group[@name="File Checks"]')
$checkElement = $document.CreateElement('check')
$checkElement.SetAttribute('name', 'Custom File Test')
$checkElement.SetAttribute('type', 'fileexists')
$checkElement.SetAttribute('path', 'C:\Windows')
[void]$group.AppendChild($checkElement)
$document.Save($customPath)
$preferencesMenu.PerformClick()
function Get-RemoteScannerMenuItems {
    param([System.Windows.Forms.ToolStripItemCollection]$Items)
    foreach ($item in $Items) {
        $item
        if ($item.DropDownItems -and $item.DropDownItems.Count -gt 0) {
            Get-RemoteScannerMenuItems -Items $item.DropDownItems
        }
    }
}
$items = @(Get-RemoteScannerMenuItems -Items $scanMenu.DropDownItems)
$customItems = @($items | Where-Object { $_.Text -eq 'Custom File Test' })
Write-Host "Custom File Test present after reload: $($customItems.Count)"
$form.Close()
Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
Remove-Item -LiteralPath $configFolder -Recurse -Force -ErrorAction SilentlyContinue
