param(
    [int]$Concurrency = 3,
    [string[]]$Hosts = @('TEST-HOST1', 'TEST-HOST2', 'TEST-HOST3')
)

$ErrorActionPreference = 'Stop'
$dataFile = Join-Path $PSScriptRoot '..\data\concurrency_test.xml'
$document = New-Object System.Xml.XmlDocument
$root = $document.CreateElement('scanner')
[void]$document.AppendChild($root)
$dataNode = $document.CreateElement('data')
[void]$root.AppendChild($dataNode)
$testHosts = @($Hosts)
if ($Concurrency -le 1 -and $testHosts.Count -gt 2) {
    $testHosts = @($testHosts | Select-Object -First 2)
} elseif ($Concurrency -gt 1) {
    $concurrencyNode = $document.CreateElement('concurrency')
    $concurrencyNode.InnerText = [string]$Concurrency
    [void]$dataNode.AppendChild($concurrencyNode)
}
[void]$dataNode.AppendChild($document.CreateElement('users'))
$scanNode = $document.CreateElement('scan')
[void]$root.AppendChild($scanNode)
foreach ($name in $testHosts) {
    $objectNode = $document.CreateElement('object')
    $objectNode.SetAttribute('name', $name)
    [void]$scanNode.AppendChild($objectNode)
    [void]$objectNode.AppendChild($document.CreateElement('scan'))
    [void]$objectNode.AppendChild($document.CreateElement('data'))
}
$document.Save($dataFile)

function Get-Controls {
    param([System.Windows.Forms.Control]$Parent)
    foreach ($control in $Parent.Controls) {
        $control
        Get-Controls -Parent $control
    }
}
function Find-MenuItemByText {
    param([System.Windows.Forms.ToolStripItemCollection]$Items, [string]$Text)
    foreach ($item in $Items) {
        if ($item.Text -eq $Text) { return $item }
        if ($item -is [System.Windows.Forms.ToolStripMenuItem] -and $item.HasDropDownItems) {
            $found = Find-MenuItemByText -Items $item.DropDownItems -Text $Text
            if ($found) { return $found }
        }
    }
    return $null
}

$result = @(. (Join-Path $PSScriptRoot '..\RemoteScanner.ps1') `
    -DataFile $dataFile -ConfigFile (Join-Path $PSScriptRoot '..\config\basic.xml') -NoRun)
$form = $result | Where-Object { $_ -is [System.Windows.Forms.Form] } | Select-Object -First 1
if (-not $form) { throw 'No GUI form returned' }
$controls = @(Get-Controls -Parent $form)
$summaryGrid = $controls | Where-Object {
    $_ -is [System.Windows.Forms.DataGridView] -and $_.Columns.Count -gt 0 -and
    $_.Columns[0].HeaderText -eq 'Selection'
} | Select-Object -First 1
if (-not $summaryGrid) {
    $summaryGrid = $controls | Where-Object { $_ -is [System.Windows.Forms.DataGridView] -and $_.Columns.Count -eq 10 } |
        Select-Object -First 1
}
if (-not $summaryGrid) { throw 'Summary grid not found' }
$startButton = $controls | Where-Object {
    $_ -is [System.Windows.Forms.Button] -and $_.Text -eq 'Start Scan'
} | Select-Object -First 1
if (-not $startButton) { throw 'Start Scan button not found' }
$selectedCheckLabel = $controls | Where-Object { $_.Name -eq 'SelectedCheckLabel' } | Select-Object -First 1
Write-Host "Start button type: $($startButton.GetType().FullName)"
$stopButton = $controls | Where-Object {
    $_ -is [System.Windows.Forms.Button] -and $_.Text -eq 'Stop Scan'
} | Select-Object -First 1
if ($stopButton) { Write-Host "Stop button type: $($stopButton.GetType().FullName)" }
if ($selectedCheckLabel) {
    Write-Host "Initial selected-check label: $($selectedCheckLabel.Text)"
} else {
    Write-Host 'Selected-check label not found'
}
$statusBarItem = $null
foreach ($control in $controls) {
    if ($control -is [System.Windows.Forms.StatusStrip]) {
        $statusBarItem = $control.Items |
            Where-Object { $_ -is [System.Windows.Forms.ToolStripStatusLabel] } |
            Select-Object -First 1
    }
}
if ($statusBarItem) { Write-Host "Initial status bar: $($statusBarItem.Text)" }
$checkItem = $null
foreach ($control in $controls) {
    if ($control -is [System.Windows.Forms.MenuStrip]) {
        $checkItem = Find-MenuItemByText -Items $control.Items -Text 'File Exists - hosts'
        if ($checkItem) { break }
    }
}
if (-not $checkItem) { throw 'File Exists - hosts menu item not found' }
$checkItem.PerformClick()
if ($selectedCheckLabel) {
    Write-Host "Selected check label after selection: $($selectedCheckLabel.Text)"
}
foreach ($row in $summaryGrid.Rows) {
    if (-not $row.IsNewRow) { $row.Cells[0].Value = $true }
}
$elapsed = Measure-Command { $startButton.PerformClick() }
Write-Host "Concurrency $Concurrency scan elapsed: $($elapsed.TotalSeconds) seconds"
$mainDocument = Load-ScannerData -Path $dataFile
foreach ($name in $testHosts) {
    $objectNode = Find-ComputerObject -Document $mainDocument -Computer $name
    if (-not $objectNode) {
        Write-Host "$name object missing"
        continue
    }
    $summary = Get-ObjectSummary -ObjectNode $objectNode
    Write-Host "$name success=$($summary['successpoints']) failure=$($summary['failurepoints']) network=$($summary['networkstatus'])"
}
if ($statusBarItem) { Write-Host "Status bar after scan: $($statusBarItem.Text)" }
$form.Close()
Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
