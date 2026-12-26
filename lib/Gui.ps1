Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName Microsoft.VisualBasic

$script:RemoteScannerLibRoot = $PSScriptRoot
if (-not $script:RemoteScannerLibRoot) {
    $script:RemoteScannerLibRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
}

function New-RemoteScannerMenuItem {
    param([string]$Text)
    $item = New-Object System.Windows.Forms.ToolStripMenuItem
    $item.Text = $Text
    return $item
}

function Add-RemoteScannerMenuCommand {
    param(
        [System.Windows.Forms.ToolStripMenuItem]$Menu,
        [string]$Text,
        [scriptblock]$Command
    )
    $item = New-RemoteScannerMenuItem -Text $Text
    if ($Command) { $item.add_Click($Command) }
    [void]$Menu.DropDownItems.Add($item)
}

function Get-RemoteScannerCustomConfigPath {
    param([string]$ConfigFile)
    $folder = Split-Path -Parent $ConfigFile
    if ([string]::IsNullOrWhiteSpace($folder)) {
        $folder = Join-Path (Get-Location).Path 'config'
    }
    $customPath = Join-Path $folder 'custom_checks.xml'
    $templatePath = Join-Path $folder 'custom_checks.template.xml'
    if (-not (Test-Path -LiteralPath $customPath) -and (Test-Path -LiteralPath $templatePath)) {
        Copy-Item -LiteralPath $templatePath -Destination $customPath -Force
    }
    return $customPath
}

function Import-RemoteScannerConfig {
    param([string]$Path)
    $document = New-Object System.Xml.XmlDocument
    $document.Load($Path)
    if ($document.DocumentElement.Name -ne 'scanner') {
        throw "Not a RemoteScanner config file (expected <scanner> root): $Path"
    }
    if (-not $document.DocumentElement.SelectSingleNode('groups')) {
        [void]$document.DocumentElement.AppendChild($document.CreateElement('groups'))
    }
    return $document
}

function Get-RemoteScannerConfigStamp {
    param([string]$Path)
    $item = Get-Item -LiteralPath $Path -ErrorAction SilentlyContinue
    if (-not $item) { return $null }
    return "$($item.LastWriteTimeUtc.Ticks):$($item.Length)"
}

. (Join-Path $PSScriptRoot 'CustomChecksEditor.ps1')

function Get-RemoteScannerConcurrency {
    param([string]$DataFile)
    $document = Load-ScannerData -Path $DataFile
    $node = $document.DocumentElement.SelectSingleNode('data/concurrency')
    if (-not $node) { return 1 }
    $number = 0
    $text = ([string]$node.InnerText).Trim()
    if ([int]::TryParse($text, [ref]$number) -and $number -gt 0) {
        return $number
    }
    return 1
}

function Merge-RemoteScannerScanResults {
    param(
        [System.Xml.XmlDocument]$MainDocument,
        [System.Xml.XmlDocument]$TempDocument,
        [string]$Computer
    )
    $tempObject = Find-ComputerObject -Document $TempDocument -Computer $Computer
    if (-not $tempObject) { return $null }
    $mainObject = Find-ComputerObject -Document $MainDocument -Computer $Computer
    if (-not $mainObject) {
        $mainObject = Ensure-ComputerObject -Document $MainDocument -Computer $Computer
    }
    foreach ($oldScan in @($mainObject.SelectNodes('scan'))) {
        [void]$mainObject.RemoveChild($oldScan)
    }
    $tempScan = $tempObject.SelectSingleNode('scan')
    if ($tempScan) {
        $imported = $MainDocument.ImportNode($tempScan, $true)
        [void]$mainObject.AppendChild($imported)
    }
    return Get-ObjectSummary -ObjectNode $mainObject
}

function Clear-RemoteScannerGridSelection {
    param([System.Windows.Forms.DataGridView]$Grid)
    $Grid.ClearSelection()
    try {
        if ($Grid.CurrentCell) { $Grid.CurrentCell = $null }
    } catch { }
}

function Refresh-RemoteScannerSummary {
    param(
        [System.Windows.Forms.DataGridView]$Grid,
        [System.Xml.XmlDocument]$Document
    )
    $Grid.Rows.Clear()
    foreach ($objectNode in $Document.DocumentElement.SelectNodes('scan/object')) {
        $computer = $objectNode.GetAttribute('name')
        $summary = Get-ObjectSummary -ObjectNode $objectNode
        $row = New-Object System.Windows.Forms.DataGridViewRow
        $row.CreateCells($Grid)
        $selected = $objectNode.GetAttribute('selected')
        $row.Cells[0].Value = ($selected -eq 'true')
        $values = @(
            $computer, $summary['networkstatus'], $summary['ipaddress'],
            $summary['status'], $summary['field1'], $summary['field2'],
            $summary['field3'], $summary['timestarted'],
            $summary['successpoints'], $summary['failurepoints']
        )
        for ($index = 0; $index -lt $values.Count; $index++) {
            $row.Cells[$index + 1].Value = [string]$values[$index]
        }
        [void]$Grid.Rows.Add($row)
    }
    Clear-RemoteScannerGridSelection -Grid $Grid
}

function Update-RemoteScannerSummaryRow {
    param(
        [System.Windows.Forms.DataGridView]$Grid,
        [string]$Computer,
        [hashtable]$Summary
    )
    foreach ($row in $Grid.Rows) {
        if ($row.IsNewRow) { continue }
        if ([string]$row.Cells[1].Value -ne $Computer.ToUpperInvariant()) { continue }
        $failurePoints = [string]$Summary['failurepoints']
        if ($failurePoints -eq '0') {
            # A fully successful check has no failure points: auto-unselect.
            $row.Cells[0].Value = $false
        } elseif ($failurePoints -ne '') {
            # Failure points remain selected for troubleshooting/retry.
            $row.Cells[0].Value = $true
        }
        # An empty summary leaves the current selection unchanged.
        $values = @(
            $Summary['networkstatus'], $Summary['ipaddress'], $Summary['status'],
            $Summary['field1'], $Summary['field2'], $Summary['field3'],
            $Summary['timestarted'], $Summary['successpoints'],
            $Summary['failurepoints']
        )
        for ($index = 0; $index -lt $values.Count; $index++) {
            $row.Cells[$index + 2].Value = [string]$values[$index]
        }
    }
}

function Read-RemoteScannerHostnames {
    param([string]$Text)
    $names = @()
    foreach ($line in ($Text -split '\r?\n')) {
        $line = $line.Trim()
        if ($line.Length -eq 0) { continue }
        $line = ($line -split '#')[0]
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        foreach ($token in ($line -split '[,;\s]+')) {
            $clean = $token.Trim()
            if ($clean.Length -gt 0) { $names += $clean }
        }
    }
    return $names
}

function Commit-RemoteScannerGridEdit {
    param([System.Windows.Forms.DataGridView]$Grid)
    if ($null -eq $Grid) { return }
    if ($Grid.IsCurrentCellDirty) {
        [void]$Grid.CommitEdit([System.Windows.Forms.DataGridViewDataErrorContexts]::Commit)
    }
    if ($Grid.IsCurrentCellInEditMode) { $Grid.EndEdit() }
}

function Test-RemoteScannerRowSelected {
    param([System.Windows.Forms.DataGridViewRow]$Row)
    $value = $Row.Cells[0].Value
    if ($value -is [bool]) { return $value }
    $text = [string]$value
    return ($text -eq 'True' -or $text -eq '1' -or $text -eq '-1')
}

function Select-RemoteScannerComputers {
    param(
        [System.Windows.Forms.DataGridView]$Grid,
        [string[]]$Computers
    )
    $lookup = @{}
    foreach ($computer in $Computers) {
        $clean = [string]$computer.Trim()
        if ($clean.Length -gt 0) { $lookup[$clean.ToUpperInvariant()] = $true }
    }
    foreach ($row in $Grid.Rows) {
        if ($row.IsNewRow) { continue }
        $computer = [string]$row.Cells[1].Value
        if ([string]::IsNullOrWhiteSpace($computer)) { continue }
        $key = $computer.ToUpperInvariant()
        if ($lookup.ContainsKey($key)) { $row.Cells[0].Value = $true }
    }
}

function Confirm-RemoteScannerAction {
    param(
        [System.Windows.Forms.Form]$Form,
        [string]$Message,
        [string]$Title,
        [hashtable]$State
    )
    if ($State.NoRun) { return $true }
    $result = [System.Windows.Forms.MessageBox]::Show(
        $Form, $Message, $Title,
        [System.Windows.Forms.MessageBoxButtons]::YesNo,
        [System.Windows.Forms.MessageBoxIcon]::Question
    )
    return ($result -eq [System.Windows.Forms.DialogResult]::Yes)
}

function Show-RemoteScannerFyi {
    param([string]$Message, [hashtable]$State)
    if ($State.NoRun) {
        Write-Host "FYI: $Message"
        return
    }
    [void][System.Windows.Forms.MessageBox]::Show(
        $Message, 'RemoteScanner - FYI',
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Information
    )
}

function Save-RemoteScannerSelections {
    param(
        [System.Windows.Forms.DataGridView]$Grid,
        [string]$DataFile,
        [hashtable]$State
    )
    Commit-RemoteScannerGridEdit -Grid $Grid
    $document = Load-ScannerData -Path $DataFile
    $updated = $false
    foreach ($row in $Grid.Rows) {
        if ($row.IsNewRow) { continue }
        $computer = [string]$row.Cells[1].Value
        if ([string]::IsNullOrWhiteSpace($computer)) { continue }
        $objectNode = Find-ComputerObject -Document $document -Computer $computer
        if (-not $objectNode) { continue }
        $selected = Test-RemoteScannerRowSelected -Row $row
        $value = if ($selected) { 'true' } else { 'false' }
        $objectNode.SetAttribute('selected', $value)
        $updated = $true
    }
    if ($updated) {
        Save-ScannerData -Document $document -Path $DataFile
        $State.Document = $document
    }
}

function Add-RemoteScannerSummaryRow {
    param(
        [System.Windows.Forms.DataGridView]$Grid,
        [string]$Computer,
        [hashtable]$Summary,
        [switch]$Select
    )
    $computerName = $Computer.ToUpperInvariant()
    foreach ($row in $Grid.Rows) {
        if ($row.IsNewRow) { continue }
        $current = [string]$row.Cells[1].Value
        if ($current.ToUpperInvariant() -eq $computerName) { return $false }
    }
    if (-not $Summary) { $Summary = @{} }
    $row = New-Object System.Windows.Forms.DataGridViewRow
    $row.CreateCells($Grid)
    $row.Cells[0].Value = $Select.IsPresent
    $values = @(
        $computerName, $Summary['networkstatus'], $Summary['ipaddress'],
        $Summary['status'], $Summary['field1'], $Summary['field2'],
        $Summary['field3'], $Summary['timestarted'],
        $Summary['successpoints'], $Summary['failurepoints']
    )
    for ($index = 0; $index -lt $values.Count; $index++) {
        $row.Cells[$index + 1].Value = [string]$values[$index]
    }
    [void]$Grid.Rows.Add($row)
    return $true
}

function Add-RemoteScannerHostnames {
    param(
        [System.Xml.XmlDocument]$Document,
        [string[]]$Hostnames,
        [System.Windows.Forms.DataGridView]$Grid,
        [hashtable]$State
    )
    $added = 0
    $newRows = @()
    $newRowKeys = @{}
    $duplicates = @()
    $duplicateKeys = @{}
    foreach ($hostname in $Hostnames) {
        $clean = [string]$hostname.Trim()
        if ($clean.Length -eq 0) { continue }
        $existing = Find-ComputerObject -Document $Document -Computer $clean
        if (-not $existing) { $added++ }
        $null = Ensure-ComputerObject -Document $Document -Computer $clean

        # Do not rebuild or alter rows already in the grid. Only append
        # computers that are not already represented by a row.
        $rowExists = $false
        foreach ($row in $Grid.Rows) {
            if ($row.IsNewRow) { continue }
            $current = [string]$row.Cells[1].Value
            if ($current.ToUpperInvariant() -eq $clean.ToUpperInvariant()) {
                $rowExists = $true
                break
            }
        }
        if ($existing -or $rowExists) {
            $duplicateKey = $clean.ToUpperInvariant()
            if (-not $duplicateKeys.ContainsKey($duplicateKey)) {
                $duplicateKeys[$duplicateKey] = $true
                $duplicates += $clean
            }
        }
        if (-not $rowExists) {
            $key = $clean.ToUpperInvariant()
            if (-not $newRowKeys.ContainsKey($key)) {
                $newRowKeys[$key] = $true
                $newRows += $clean
            }
        }
    }
    if ($added -gt 0) {
        Save-ScannerData -Document $Document -Path $State.DataFile
    }
    $State.Document = $Document
    $rowsAdded = 0
    foreach ($clean in $newRows) {
        $objectNode = Find-ComputerObject -Document $Document -Computer $clean
        $summary = if ($objectNode) {
            Get-ObjectSummary -ObjectNode $objectNode
        } else {
            @{}
        }
        $rowAdded = Add-RemoteScannerSummaryRow -Grid $Grid `
            -Computer $clean -Summary $summary -Select
        if ($rowAdded) { $rowsAdded++ }
    }
    if ($rowsAdded -gt 0) {
        Save-RemoteScannerSelections -Grid $Grid `
            -DataFile $State.DataFile -State $State
        Clear-RemoteScannerGridSelection -Grid $Grid
    }
    if ($duplicates.Count -gt 0) {
        $message = if ($duplicates.Count -eq 1) {
            "$($duplicates[0]) is already on the list."
        } else {
            "Already on the list: $($duplicates -join ', ')"
        }
        Show-RemoteScannerFyi -Message $message -State $State
    }
    return $added
}

function Remove-RemoteScannerRows {
    param(
        [System.Windows.Forms.DataGridView]$Grid,
        [string]$DataFile,
        [hashtable]$State,
        [switch]$SelectedOnly
    )
    Commit-RemoteScannerGridEdit -Grid $Grid
    $document = Load-ScannerData -Path $DataFile
    $removed = 0
    for ($index = $Grid.Rows.Count - 1; $index -ge 0; $index--) {
        $row = $Grid.Rows[$index]
        if ($row.IsNewRow) { continue }
        $selected = Test-RemoteScannerRowSelected -Row $row
        if ($SelectedOnly) {
            if (-not $selected) { continue }
        } else {
            if ($selected) { continue }
        }
        $computer = [string]$row.Cells[1].Value
        $objectNode = Find-ComputerObject -Document $document -Computer $computer
        if ($objectNode) {
            [void]$objectNode.ParentNode.RemoveChild($objectNode)
        }
        $Grid.Rows.RemoveAt($index)
        $removed++
    }
    if ($removed -gt 0) {
        Save-ScannerData -Document $document -Path $DataFile
        $State.Document = $document
    }
    return $removed
}

function Clear-RemoteScannerScanData {
    param(
        [System.Windows.Forms.DataGridView]$Grid,
        [System.Windows.Forms.DataGridView]$DetailGrid,
        [string]$DataFile,
        [hashtable]$State
    )
    Commit-RemoteScannerGridEdit -Grid $Grid
    $document = Load-ScannerData -Path $DataFile
    $cleared = 0
    foreach ($objectNode in @($document.DocumentElement.SelectNodes('scan/object'))) {
        # Remove only the nested scan results. Keep the host object and its
        # <data> node so the hostname remains in the summary table.
        foreach ($scanNode in @($objectNode.SelectNodes('scan'))) {
            [void]$objectNode.RemoveChild($scanNode)
        }
        $objectNode.SetAttribute('selected', 'true')
        $cleared++
    }
    if ($cleared -gt 0) {
        Save-ScannerData -Document $document -Path $DataFile
        $State.Document = $document
        Refresh-RemoteScannerSummary -Grid $Grid -Document $document
        if ($null -ne $DetailGrid) { $DetailGrid.Rows.Clear() }
        Clear-RemoteScannerGridSelection -Grid $Grid
    }
    return $cleared
}

function Copy-RemoteScannerSelection {
    param([System.Windows.Forms.DataGridView]$Grid, [switch]$All)
    Commit-RemoteScannerGridEdit -Grid $Grid
    $names = @()
    foreach ($row in $Grid.Rows) {
        if ($row.IsNewRow) { continue }
        if ($All) {
            $names += [string]$row.Cells[1].Value
        } elseif (Test-RemoteScannerRowSelected -Row $row) {
            $names += [string]$row.Cells[1].Value
        }
    }
    if ($names.Count -eq 0) { return $false }
    [System.Windows.Forms.Clipboard]::SetText($names -join "`r`n")
    return $true
}

function Copy-RemoteScannerAllRows {
    param([System.Windows.Forms.DataGridView]$Grid, [switch]$SelectedOnly)
    Commit-RemoteScannerGridEdit -Grid $Grid
    $lines = @()
    $rowLines = @()
    $headers = @()
    for ($index = 1; $index -lt $Grid.Columns.Count; $index++) {
        $headers += $Grid.Columns[$index].HeaderText
    }
    # Headers are added only after at least one row is copied.
    foreach ($row in $Grid.Rows) {
        if ($row.IsNewRow) { continue }
        if ($SelectedOnly) {
            if (-not (Test-RemoteScannerRowSelected -Row $row)) { continue }
        }
        $values = @()
        for ($index = 0; $index -lt $Grid.Columns.Count; $index++) {
            $value = [string]$row.Cells[$index].Value
            $value = $value.Replace("`t", ' ').Replace("`r", ' ').Replace("`n", ' ')
            $values += $value
        }
        $rowLines += ($values -join "`t")
    }
    if ($rowLines.Count -eq 0) { return $false }
    if ($headers.Count -gt 0) { $lines += ($headers -join "`t") }
    $lines += $rowLines
    [System.Windows.Forms.Clipboard]::SetText($lines -join "`r`n")
    return $true
}

function Show-RemoteScannerGui {
    param([string]$DataFile, [string]$ConfigFile, [switch]$NoRun, [hashtable]$State)

    # GetNewClosure() creates a new script module for $script: variables.
    # A shared hashtable keeps GUI state and Stop Scan consistent across
    # event-handler closures.
    $state = $State
    if (-not $state) { $state = @{ StopRequested = $false } }
    $state.SelectedCheck = 'all'
    $state.SelectedLabel = 'All Basic Checks'
    $state['SelectedParameters'] = @{}
    $state.Scanning = $false
    $state.StopRequested = $false
    $state.DataFile = $DataFile
    $state.ConfigFile = $ConfigFile
    $state.CustomConfigFile = Get-RemoteScannerCustomConfigPath -ConfigFile $ConfigFile
    $state.ConfigDocument = $null
    $state.CustomConfigDocument = $null
    $state.ConfigStamps = @{}
    $state.ConfigErrors = @{}
    $state.Document = Load-ScannerData -Path $DataFile
    $state.NoRun = [bool]$NoRun
    $state.ProjectRoot = Split-Path -Parent $script:RemoteScannerLibRoot
    $state.WorkerScript = Join-Path $script:RemoteScannerLibRoot 'ScanWorker.ps1'

    $form = New-Object System.Windows.Forms.Form
    $form.Text = 'RemoteScanner PowerShell 0.1'
    $form.Width = 1400
    $form.Height = 900
    $form.StartPosition = 'CenterScreen'

    # Native menu strip: File / Scan / Preferences / Help.
    $menuStrip = New-Object System.Windows.Forms.MenuStrip
    $fileMenu = New-RemoteScannerMenuItem -Text 'File'
    $scanMenu = New-RemoteScannerMenuItem -Text 'Scan'
    $preferencesMenu = New-RemoteScannerMenuItem -Text 'Preferences'
    $helpMenu = New-RemoteScannerMenuItem -Text 'Help'
    [void]$menuStrip.Items.Add($fileMenu)
    [void]$menuStrip.Items.Add($scanMenu)
    [void]$menuStrip.Items.Add($preferencesMenu)
    [void]$menuStrip.Items.Add($helpMenu)
    $form.MainMenuStrip = $menuStrip

    # Summary and detail grids.
    $summaryGrid = New-Object System.Windows.Forms.DataGridView
    $summaryGrid.Dock = 'Fill'
    $summaryGrid.AllowUserToAddRows = $false
    $summaryGrid.AllowUserToDeleteRows = $false
    $summaryGrid.RowHeadersVisible = $false
    $summaryGrid.AutoSizeColumnsMode = 'Fill'
    # Keep checkbox selection independent from row highlighting so multiple
    # rows can be checked and copied together.
    $summaryGrid.SelectionMode = 'CellSelect'
    $summaryGrid.MultiSelect = $true
    $selectColumn = New-Object System.Windows.Forms.DataGridViewCheckBoxColumn
    $selectColumn.Name = 'Select'
    $selectColumn.HeaderText = 'Selection'
    $selectColumn.TrueValue = $true
    $selectColumn.FalseValue = $false
    $selectColumn.Width = 70
    $selectColumn.ReadOnly = $false
    [void]$summaryGrid.Columns.Add($selectColumn)
    $summaryHeadings = @(
        'Computer Name', 'Network Status', 'IP Address', 'Status',
        'Notes 1', 'Notes 2', 'Notes 3', 'Time Started',
        'Success Points', 'Failure Points'
    )
    for ($index = 0; $index -lt $summaryHeadings.Count; $index++) {
        $column = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
        $column.Name = "Summary$index"
        $column.HeaderText = $summaryHeadings[$index]
        $column.ReadOnly = $true
        $column.AutoSizeMode = 'Fill'
        [void]$summaryGrid.Columns.Add($column)
    }

    $detailGrid = New-Object System.Windows.Forms.DataGridView
    $detailGrid.Dock = 'Fill'
    $detailGrid.AllowUserToAddRows = $false
    $detailGrid.AllowUserToDeleteRows = $false
    $detailGrid.RowHeadersVisible = $false
    $detailGrid.ReadOnly = $true
    $detailGrid.AutoSizeColumnsMode = 'Fill'
    $detailHeadings = @('Result', 'Verification', 'Name', 'Comment')
    for ($index = 0; $index -lt $detailHeadings.Count; $index++) {
        $column = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
        $column.Name = "Detail$index"
        $column.HeaderText = $detailHeadings[$index]
        $column.AutoSizeMode = 'Fill'
        [void]$detailGrid.Columns.Add($column)
    }

    # Two resizable panes, similar to the HTA/Python summary/detail layout.
    $table = New-Object System.Windows.Forms.TableLayoutPanel
    $table.Dock = 'Fill'
    $table.ColumnCount = 1
    $table.RowCount = 2
    $topStyle = [System.Windows.Forms.RowStyle]::new([System.Windows.Forms.SizeType]::Percent, [single]60)
    $bottomStyle = [System.Windows.Forms.RowStyle]::new([System.Windows.Forms.SizeType]::Percent, [single]40)
    [void]$table.RowStyles.Add($topStyle)
    [void]$table.RowStyles.Add($bottomStyle)
    [void]$table.Controls.Add($summaryGrid, 0, 0)
    $summaryGrid.Dock = 'Fill'
    [void]$table.Controls.Add($detailGrid, 0, 1)
    $detailGrid.Dock = 'Fill'

    # Native buttons and selected-check label below the menu strip.
    $toolPanel = New-Object System.Windows.Forms.Panel
    $toolPanel.Dock = 'Top'
    $toolPanel.Height = 45
    $startButton = New-Object System.Windows.Forms.Button
    $startButton.Name = 'StartScanButton'
    $startButton.Text = 'Start Scan'
    $startButton.Left = 10
    $startButton.Top = 7
    $startButton.Width = 110
    $startButton.Height = 30
    $startButton.FlatStyle = 'Standard'
    $startButton.UseVisualStyleBackColor = $true
    $stopButton = New-Object System.Windows.Forms.Button
    $stopButton.Name = 'StopScanButton'
    $stopButton.Text = 'Stop Scan'
    $stopButton.Left = 130
    $stopButton.Top = 7
    $stopButton.Width = 110
    $stopButton.Height = 30
    $stopButton.FlatStyle = 'Standard'
    $stopButton.UseVisualStyleBackColor = $true
    $scanNodeLabel = New-Object System.Windows.Forms.Label
    $scanNodeLabel.Name = 'SelectedCheckLabel'
    $scanNodeLabel.Text = $state.SelectedLabel
    $scanNodeLabel.Left = 260
    $scanNodeLabel.Top = 12
    $scanNodeLabel.AutoSize = $true
    [void]$toolPanel.Controls.Add($startButton)
    [void]$toolPanel.Controls.Add($stopButton)
    [void]$toolPanel.Controls.Add($scanNodeLabel)

    $statusStrip = New-Object System.Windows.Forms.StatusStrip
    $statusLabel = New-Object System.Windows.Forms.ToolStripStatusLabel
    $statusLabel.Text = 'Ready'
    [void]$statusStrip.Items.Add($statusLabel)

    # Add the fill panel first, then docked strips, so WinForms lays them out.
    [void]$form.Controls.Add($table)
    [void]$form.Controls.Add($toolPanel)
    [void]$form.Controls.Add($menuStrip)
    [void]$form.Controls.Add($statusStrip)

    $updateGuiStatus = {
        $dataFile = [string]$state['DataFile']
        $dataName = [System.IO.Path]::GetFileName($dataFile)
        if ([string]::IsNullOrWhiteSpace($dataName)) { $dataName = 'No data file' }
        $statusLabel.Text = "Ready - Records: $($summaryGrid.Rows.Count) - Data: $dataName"
    }.GetNewClosure()

    $rebuildGuiScanMenu = {
        $scanMenu.DropDownItems.Clear()
        Add-RemoteScannerMenuCommand -Menu $scanMenu -Text 'Start Scan' -Command {
            $startButton.PerformClick()
        }
        Add-RemoteScannerMenuCommand -Menu $scanMenu -Text 'Stop Scan' -Command {
            $state.StopRequested = $true
            $statusLabel.Text = 'Stop requested'
        }
        [void]$scanMenu.DropDownItems.Add('-')
        $sources = @()
        if ($state.ConfigDocument) { $sources += $state.ConfigDocument }
        if ($state.CustomConfigDocument) { $sources += $state.CustomConfigDocument }
        if ($sources.Count -eq 0) {
            foreach ($kind in @('ConfigFile', 'CustomConfigFile')) {
                $path = [string]$state[$kind]
                if ([string]::IsNullOrWhiteSpace($path) -or -not (Test-Path -LiteralPath $path)) { continue }
                try {
                    $document = Import-RemoteScannerConfig -Path $path
                    if ($kind -eq 'ConfigFile') { $state.ConfigDocument = $document } else { $state.CustomConfigDocument = $document }
                    $sources += $document
                } catch { }
            }
        }
        $reusableChecks = @()
        foreach ($source in $sources) {
            foreach ($checkNode in @($source.SelectNodes('//check'))) {
                if ($checkNode.GetAttribute('type').ToLowerInvariant() -eq 'multistep') { continue }
                $reusableCheck = @{
                    name = $checkNode.GetAttribute('name')
                    type = $checkNode.GetAttribute('type')
                }
                foreach ($attribute in $checkNode.Attributes) {
                    if ($attribute.Name -notin @('name', 'type', 'description')) {
                        $reusableCheck[$attribute.Name] = $attribute.Value
                    }
                }
                $reusableChecks += $reusableCheck
            }
        }
        $reusableChecksJson = ''
        if ($reusableChecks.Count -gt 0) {
            $reusableChecksJson = $reusableChecks | ConvertTo-Json -Depth 5 -Compress
        }

        $config = New-Object System.Xml.XmlDocument
        $root = $config.CreateElement('scanner')
        [void]$config.AppendChild($root)
        $groups = $config.CreateElement('groups')
        [void]$root.AppendChild($groups)
        foreach ($source in $sources) {
            foreach ($group in $source.SelectNodes('//group')) {
                [void]$groups.AppendChild($config.ImportNode($group, $true))
            }
        }
        foreach ($group in $config.SelectNodes('//group')) {
            $groupItem = New-RemoteScannerMenuItem -Text $group.GetAttribute('name')
            foreach ($check in $group.SelectNodes('check')) {
                $checkItem = New-RemoteScannerMenuItem -Text $check.GetAttribute('name')
                $parameters = @{}
                foreach ($attribute in $check.Attributes) {
                    if ($attribute.Name -notin @('name', 'type', 'description')) {
                        $parameters[$attribute.Name] = $attribute.Value
                    }
                }
                if ($check.GetAttribute('type').ToLowerInvariant() -eq 'multistep') {
                    $stepObjects = @()
                    foreach ($stepNode in @($check.SelectNodes('steps/step'))) {
                        $stepObject = @{}
                        foreach ($attribute in $stepNode.Attributes) {
                            $stepObject[$attribute.Name] = $attribute.Value
                        }
                        $stepObjects += $stepObject
                    }
                    if ($stepObjects.Count -gt 0) {
                        $parameters['stepsJson'] = $stepObjects | ConvertTo-Json -Depth 5 -Compress
                    }
                    if ($parameters.ContainsKey('stepsJson') -or $parameters.ContainsKey('steps')) {
                        $parameters['reusableChecksJson'] = $reusableChecksJson
                    }
                }
                $checkItem.Tag = @{ Type = $check.GetAttribute('type'); Parameters = $parameters }
                $checkItem.add_Click({
                    param($sender, $eventArgs)
                    if ($sender.Tag -is [hashtable]) {
                        $state['SelectedCheck'] = [string]$sender.Tag['Type']
                        $state['SelectedParameters'] = $sender.Tag['Parameters']
                    } else {
                        $state['SelectedCheck'] = [string]$sender.Tag
                        $state['SelectedParameters'] = @{}
                    }
                    $state['SelectedLabel'] = [string]$sender.Text
                    $scanNodeLabel.Text = [string]$sender.Text
                    $statusLabel.Text = "Selected: $($sender.Text)"
                })
                [void]$groupItem.DropDownItems.Add($checkItem)
            }
            [void]$scanMenu.DropDownItems.Add($groupItem)
        }
    }.GetNewClosure()

    $reloadGuiConfigs = {
        $changed = $false
        $errors = @()
        foreach ($kind in @('ConfigFile', 'CustomConfigFile')) {
            $path = [string]$state[$kind]
            if ([string]::IsNullOrWhiteSpace($path) -or -not (Test-Path -LiteralPath $path)) { continue }
            $stamp = Get-RemoteScannerConfigStamp -Path $path
            if (-not $stamp) { continue }
            if ($state.ConfigStamps[$kind] -eq $stamp -or $state.ConfigErrors[$kind] -eq $stamp) { continue }
            try {
                $document = Import-RemoteScannerConfig -Path $path
                if ($kind -eq 'ConfigFile') { $state.ConfigDocument = $document } else { $state.CustomConfigDocument = $document }
                $state.ConfigStamps[$kind] = $stamp
                $state.ConfigErrors[$kind] = $null
                $changed = $true
            } catch {
                if ($state.ConfigErrors[$kind] -ne $stamp) {
                    $errors += "$path`n$($_.Exception.Message)"
                    $state.ConfigErrors[$kind] = $stamp
                }
            }
        }
        if ($errors.Count -gt 0) {
            $message = $errors -join "`n`n"
            if ($state.NoRun) {
                Write-Host $message
            } else {
                [void][System.Windows.Forms.MessageBox]::Show(
                    $form, $message, 'Config XML Error',
                    [System.Windows.Forms.MessageBoxButtons]::OK,
                    [System.Windows.Forms.MessageBoxIcon]::Error)
            }
        }
        if ($changed) {
            & $rebuildGuiScanMenu
            $scanNodeLabel.Text = [string]$state.SelectedLabel
            & $updateGuiStatus
        }
    }.GetNewClosure()
    $scanMenu.add_Click({ & $reloadGuiConfigs }.GetNewClosure())
    $preferencesMenu.add_Click({ & $reloadGuiConfigs }.GetNewClosure())

    # Start/Stop scan handlers.
    $startButton.add_Click({
        param($sender, $eventArgs)
        Commit-RemoteScannerGridEdit -Grid $summaryGrid
        if ($state.Scanning) { return }
        $targets = @()
        foreach ($row in $summaryGrid.Rows) {
            if ($row.IsNewRow) { continue }
            if (Test-RemoteScannerRowSelected -Row $row) {
                $targets += [string]$row.Cells[1].Value
            }
        }
        if ($targets.Count -eq 0) {
            $statusLabel.Text = 'Select at least one computer in the Selection column'
            return
        }
        $state.Scanning = $true
        $form.UseWaitCursor = $true
        try {
            $state.StopRequested = $false
            $concurrency = Get-RemoteScannerConcurrency -DataFile $state.DataFile
            if ($concurrency -le 1 -or $targets.Count -eq 1) {
                foreach ($target in $targets) {
                    $selectedLabel = [string]$state['SelectedLabel']
                    $statusLabel.Text = "Scanning $target with $selectedLabel..."
                    $summary = Invoke-ScanForComputer -Computer $target `
                        -CheckType $state.SelectedCheck -DataFile $state.DataFile `
                        -Parameters $state.SelectedParameters
                    Update-RemoteScannerSummaryRow -Grid $summaryGrid `
                        -Computer $target -Summary $summary
                    if ($state.StopRequested) { break }
                }
            } else {
                $parametersJson = ''
                if ($state.SelectedParameters -and $state.SelectedParameters.Count -gt 0) {
                    $parametersJson = $state.SelectedParameters | ConvertTo-Json -Compress
                }
                for ($batchStart = 0; $batchStart -lt $targets.Count; $batchStart += $concurrency) {
                    if ($state.StopRequested) { break }
                    $batch = @($targets | Select-Object -Skip $batchStart -First $concurrency)
                    $statusLabel.Text = "Scanning $($batch.Count) host(s) with concurrency $concurrency..."
                    $batchResults = @()
                    foreach ($target in $batch) {
                        $tempData = "$($state.DataFile).concurrency_$([guid]::NewGuid().ToString('N')).xml"
                        $tempDocument = Load-ScannerData -Path $state.DataFile
                        Save-ScannerData -Document $tempDocument -Path $tempData
                        $job = Start-Job -ScriptBlock {
                            param($WorkerScript, $ProjectRoot, $DataFile, $ConfigFile, $Computer, $CheckType, $ParametersJson)
                            & $WorkerScript -WorkerProjectRoot $ProjectRoot -WorkerDataFile $DataFile `
                                -WorkerConfigFile $ConfigFile -TargetComputer $Computer -WorkerCheckType $CheckType `
                                -WorkerParametersJson $ParametersJson
                        } -ArgumentList $state.WorkerScript, $state.ProjectRoot, $tempData, `
                            $state.ConfigFile, $target, $state.SelectedCheck, $parametersJson
                        $batchResults += @{ Job = $job; Computer = $target; TempData = $tempData }
                    }
                    $pending = @($batchResults | Where-Object {
                        $_.Job.State -in @('Running', 'NotStarted', 'StopRequested')
                    })
                    while ($pending.Count -gt 0) {
                        [System.Windows.Forms.Application]::DoEvents()
                        Start-Sleep -Milliseconds 100
                        $pending = @($batchResults | Where-Object {
                            $_.Job.State -in @('Running', 'NotStarted', 'StopRequested')
                        })
                    }
                    $mainDocument = Load-ScannerData -Path $state.DataFile
                    foreach ($result in $batchResults) {
                        if ($result.Job.State -eq 'Failed') {
                            $jobErrors = @($result.Job | Receive-Job -ErrorAction SilentlyContinue)
                            $statusLabel.Text = "Scan failed for $($result.Computer): $($jobErrors -join '; ')"
                        }
                        if (Test-Path -LiteralPath $result.TempData) {
                            $tempDocument = Load-ScannerData -Path $result.TempData
                            $summary = Merge-RemoteScannerScanResults -MainDocument $mainDocument `
                                -TempDocument $tempDocument -Computer $result.Computer
                            if ($null -ne $summary) {
                                Update-RemoteScannerSummaryRow -Grid $summaryGrid `
                                    -Computer $result.Computer -Summary $summary
                            }
                        }
                        Remove-Item -LiteralPath $result.TempData -Force -ErrorAction SilentlyContinue
                        Remove-Job -Job $result.Job -Force -ErrorAction SilentlyContinue
                    }
                    Save-ScannerData -Document $mainDocument -Path $state.DataFile
                    $state.Document = $mainDocument
                }
            }
        } finally {
            $state.Scanning = $false
            $form.UseWaitCursor = $false
            & $updateGuiStatus
            Save-RemoteScannerSelections -Grid $summaryGrid `
                -DataFile $state.DataFile -State $state
        }
    }.GetNewClosure())
    $stopButton.add_Click({
        $state.StopRequested = $true
        $statusLabel.Text = 'Stop requested'
    }.GetNewClosure())

    # Show the selected computer's events in the detail pane.
    $summaryGrid.add_SelectionChanged({
        param($sender, $eventArgs)
        $row = $summaryGrid.CurrentRow
        if (-not $row -or $row.IsNewRow) { return }
        $computer = [string]$row.Cells[1].Value
        $document = Load-ScannerData -Path $state.DataFile
        $objectNode = Find-ComputerObject -Document $document -Computer $computer
        $detailGrid.Rows.Clear()
        if ($objectNode) {
            foreach ($event in $objectNode.SelectNodes('scan/event')) {
                $verification = $event.GetAttribute('verification').ToLowerInvariant()
                if (@('variable', 'quit') -contains $verification) { continue }
                [void]$detailGrid.Rows.Add(
                    $event.GetAttribute('result'), $verification,
                    $event.GetAttribute('name'), $event.GetAttribute('resultcomment')
                )
            }
        }
    }.GetNewClosure())

    # Persist checkbox selections with the XML computer objects on close.
    $form.add_FormClosing({
        Save-RemoteScannerSelections -Grid $summaryGrid `
            -DataFile $state.DataFile -State $state
    }.GetNewClosure())

    # File menu commands.
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'New Data File...' -Command {
        Save-RemoteScannerSelections -Grid $summaryGrid `
            -DataFile $state.DataFile -State $state
        $state.Document = New-ScannerDataDocument
        Save-ScannerData -Document $state.Document -Path $state.DataFile
        Refresh-RemoteScannerSummary -Grid $summaryGrid -Document $state.Document
        & $updateGuiStatus
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Open Data File...' -Command {
        $dialog = New-Object System.Windows.Forms.OpenFileDialog
        $dialog.Filter = 'XML Files (*.xml)|*.xml|All Files (*.*)|*.*'
        if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            try {
                $document = Load-ScannerData -Path $dialog.FileName
                Save-RemoteScannerSelections -Grid $summaryGrid `
                    -DataFile $state.DataFile -State $state
                $state.DataFile = $dialog.FileName
                $state.Document = $document
                Refresh-RemoteScannerSummary -Grid $summaryGrid -Document $state.Document
                & $updateGuiStatus
            } catch {
                $message = "Could not open data file: $($_.Exception.Message)"
                $statusLabel.Text = $message
                [void][System.Windows.Forms.MessageBox]::Show(
                    $form, $message, 'Open Data File',
                    [System.Windows.Forms.MessageBoxButtons]::OK,
                    [System.Windows.Forms.MessageBoxIcon]::Error
                )
            }
        }
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Save' -Command {
        try {
            Save-RemoteScannerSelections -Grid $summaryGrid `
                -DataFile $state.DataFile -State $state
            if ($state.Document) {
                Save-ScannerData -Document $state.Document -Path $state.DataFile
            }
            $statusLabel.Text = "Saved $($state['DataFile'])"
        } catch {
            $statusLabel.Text = "Save failed: $($_.Exception.Message)"
        }
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Save As...' -Command {
        if ($state.NoRun) {
            $savePath = $state.DataFile + '.saveas.xml'
        } else {
            $dialog = New-Object System.Windows.Forms.SaveFileDialog
            $dialog.Filter = 'XML Files (*.xml)|*.xml|All Files (*.*)|*.*'
            $dialog.FileName = [System.IO.Path]::GetFileName($state.DataFile)
            if ($dialog.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { return }
            $savePath = $dialog.FileName
        }
        try {
            Save-ScannerData -Document $state.Document -Path $savePath
            $state.DataFile = $savePath
            $state.Document = Load-ScannerData -Path $savePath
            Save-RemoteScannerSelections -Grid $summaryGrid `
                -DataFile $savePath -State $state
            $statusLabel.Text = "Saved as $savePath"
        } catch {
            $statusLabel.Text = "Save As failed: $($_.Exception.Message)"
        }
    }.GetNewClosure()
    [void]$fileMenu.DropDownItems.Add('-')
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Open Computer...' -Command {
        $name = [Microsoft.VisualBasic.Interaction]::InputBox('Computer name:', 'Open Computer', '')
        if ($name) {
            $document = Load-ScannerData -Path $state.DataFile
            $added = Add-RemoteScannerHostnames -Document $document `
                -Hostnames @($name) -Grid $summaryGrid -State $state
            & $updateGuiStatus
            $statusLabel.Text = "Added $added computer(s); selection checked"
        }
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Open File...' -Command {
        $dialog = New-Object System.Windows.Forms.OpenFileDialog
        $dialog.Filter = 'Text Files (*.txt)|*.txt|All Files (*.*)|*.*'
        if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            $text = Get-Content -Raw -LiteralPath $dialog.FileName
            $names = @(Read-RemoteScannerHostnames -Text $text)
            if ($names.Count -eq 0) {
                $statusLabel.Text = 'No hostnames found in the selected text file'
                return
            }
            $document = Load-ScannerData -Path $state.DataFile
            $added = Add-RemoteScannerHostnames -Document $document `
                -Hostnames $names -Grid $summaryGrid -State $state
            $statusLabel.Text = "Added $added computer(s) from $($dialog.FileName)"
        }
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Paste' -Command {
        try {
            $text = [System.Windows.Forms.Clipboard]::GetText()
            if ([string]::IsNullOrWhiteSpace($text)) {
                $statusLabel.Text = 'Clipboard is empty'
                return
            }
            $names = @(Read-RemoteScannerHostnames -Text $text)
            if ($names.Count -eq 0) {
                $statusLabel.Text = 'No hostnames found on the clipboard'
                return
            }
            $document = Load-ScannerData -Path $state.DataFile
            $added = Add-RemoteScannerHostnames -Document $document `
                -Hostnames $names -Grid $summaryGrid -State $state
            $statusLabel.Text = "Added $added computer(s) from clipboard"
        } catch {
            $statusLabel.Text = "Paste failed: $($_.Exception.Message)"
        }
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Select All' -Command {
        foreach ($row in $summaryGrid.Rows) {
            if (-not $row.IsNewRow) { $row.Cells[0].Value = $true }
        }
        Save-RemoteScannerSelections -Grid $summaryGrid `
            -DataFile $state.DataFile -State $state
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Unselect All' -Command {
        foreach ($row in $summaryGrid.Rows) {
            if (-not $row.IsNewRow) { $row.Cells[0].Value = $false }
        }
        Clear-RemoteScannerGridSelection -Grid $summaryGrid
        Save-RemoteScannerSelections -Grid $summaryGrid `
            -DataFile $state.DataFile -State $state
        $statusLabel.Text = 'All computers unselected'
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Invert Selection' -Command {
        Commit-RemoteScannerGridEdit -Grid $summaryGrid
        # A newly loaded grid can automatically highlight its first row.
        # That highlight is not a user Selection value, so clear it and
        # invert only the actual checkbox states.
        Clear-RemoteScannerGridSelection -Grid $summaryGrid
        foreach ($row in $summaryGrid.Rows) {
            if (-not $row.IsNewRow) {
                $selected = Test-RemoteScannerRowSelected -Row $row
                $row.Cells[0].Value = -not $selected
            }
        }
        Clear-RemoteScannerGridSelection -Grid $summaryGrid
        Save-RemoteScannerSelections -Grid $summaryGrid `
            -DataFile $state.DataFile -State $state
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Delete Unselected' -Command {
        $removed = Remove-RemoteScannerRows -Grid $summaryGrid `
            -DataFile $state.DataFile -State $state
        $detailGrid.Rows.Clear()
        $statusLabel.Text = "Removed $removed unselected computer(s)"
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Copy Selected Hostname' -Command {
        $copied = Copy-RemoteScannerSelection -Grid $summaryGrid
        if ($copied) {
            $statusLabel.Text = 'Selected hostnames copied to clipboard'
        } else {
            $statusLabel.Text = 'Select hostnames to copy'
        }
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Copy All Hostname' -Command {
        $copied = Copy-RemoteScannerSelection -Grid $summaryGrid -All
        if ($copied) {
            $statusLabel.Text = 'All hostnames copied to clipboard'
        } else {
            $statusLabel.Text = 'No hostnames to copy'
        }
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Copy Selected Rows' -Command {
        $copied = Copy-RemoteScannerAllRows -Grid $summaryGrid -SelectedOnly
        if ($copied) {
            $statusLabel.Text = 'Selected rows copied to clipboard'
        } else {
            $statusLabel.Text = 'Select rows to copy'
        }
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Copy All Rows' -Command {
        $copied = Copy-RemoteScannerAllRows -Grid $summaryGrid
        if ($copied) {
            $statusLabel.Text = 'All rows copied to clipboard'
        } else {
            $statusLabel.Text = 'No rows to copy'
        }
    }.GetNewClosure()
    [void]$fileMenu.DropDownItems.Add('-')
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Delete All' -Command {
        $confirmed = Confirm-RemoteScannerAction -Form $form `
            -Message 'Delete all computers from the table and data file?' `
            -Title 'Delete All' -State $state
        if (-not $confirmed) { return }
        $state.Document = New-ScannerDataDocument
        Save-ScannerData -Document $state.Document -Path $state.DataFile
        $summaryGrid.Rows.Clear()
        $detailGrid.Rows.Clear()
        & $updateGuiStatus
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Delete Selected' -Command {
        $selectedCount = 0
        foreach ($row in $summaryGrid.Rows) {
            if ($row.IsNewRow) { continue }
            if (Test-RemoteScannerRowSelected -Row $row) { $selectedCount++ }
        }
        if ($selectedCount -eq 0) {
            $statusLabel.Text = 'No selected computers'
            return
        }
        $confirmed = Confirm-RemoteScannerAction -Form $form `
            -Message "Delete $selectedCount selected computer(s)?" `
            -Title 'Delete Selected' -State $state
        if (-not $confirmed) { return }
        $removed = Remove-RemoteScannerRows -Grid $summaryGrid `
            -DataFile $state.DataFile -State $state -SelectedOnly
        $detailGrid.Rows.Clear()
        $statusLabel.Text = "Removed $removed selected computer(s)"
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Delete Scan Data (Keep Hosts)' -Command {
        try {
            $cleared = Clear-RemoteScannerScanData -Grid $summaryGrid `
                -DetailGrid $detailGrid -DataFile $state.DataFile -State $state
            if ($cleared -eq 0) {
                $statusLabel.Text = 'No computers to clear'
            } else {
                $statusLabel.Text = "Deleted scan data for $cleared computer(s); all hosts selected"
            }
        } catch {
            $statusLabel.Text = "Delete scan data failed: $($_.Exception.Message)"
        }
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Close' -Command {
        $form.Close()
    }.GetNewClosure()

    # Keep the File menu in the requested order, including separators.
    $desiredFileItems = @(
        'New Data File...', 'Open Data File...', 'Save', 'Save As...', '-',
        'Open Computer...', 'Open File...', 'Paste', '-',
        'Copy Selected Hostname', 'Copy All Hostname',
        'Copy Selected Rows', 'Copy All Rows', '-',
        'Select All', 'Unselect All', 'Invert Selection', '-',
        'Delete All', 'Delete Selected', 'Delete Unselected', 'Delete Scan Data (Keep Hosts)', '-',
        'Close'
    )
    $fileItems = @($fileMenu.DropDownItems |
        Where-Object { $_ -is [System.Windows.Forms.ToolStripMenuItem] })
    while ($fileMenu.DropDownItems.Count -gt 0) {
        $fileMenu.DropDownItems.RemoveAt(0)
    }
    foreach ($text in $desiredFileItems) {
        if ($text -eq '-') {
            [void]$fileMenu.DropDownItems.Add('-')
            continue
        }
        $item = $fileItems | Where-Object { $_.Text -eq $text } |
            Select-Object -First 1
        if ($item) { [void]$fileMenu.DropDownItems.Add($item) }
    }

    Add-RemoteScannerMenuCommand -Menu $preferencesMenu -Text 'Load Basic Config File' -Command {
        if ($state.NoRun) {
            & $reloadGuiConfigs
            & $rebuildGuiScanMenu
            return
        }
        $dialog = New-Object System.Windows.Forms.OpenFileDialog
        $dialog.Filter = 'XML Files (*.xml)|*.xml|All Files (*.*)|*.*'
        if ($dialog.ShowDialog() -eq 'OK') {
            try {
                $document = Import-RemoteScannerConfig -Path $dialog.FileName
                $state.ConfigFile = $dialog.FileName
                $state.ConfigDocument = $document
                $state.ConfigStamps['ConfigFile'] = Get-RemoteScannerConfigStamp -Path $dialog.FileName
                $state.ConfigErrors['ConfigFile'] = $null
                $state.CustomConfigFile = Get-RemoteScannerCustomConfigPath -ConfigFile $dialog.FileName
                $state.CustomConfigDocument = $null
                $state.ConfigStamps['CustomConfigFile'] = $null
                $state.ConfigErrors['CustomConfigFile'] = $null
                & $reloadGuiConfigs
                & $rebuildGuiScanMenu
                $scanNodeLabel.Text = [string]$state.SelectedLabel
            } catch {
                [void][System.Windows.Forms.MessageBox]::Show(
                    $form, "Could not load config: $($_.Exception.Message)", 'Config XML Error',
                    [System.Windows.Forms.MessageBoxButtons]::OK,
                    [System.Windows.Forms.MessageBoxIcon]::Error)
            }
        }
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $preferencesMenu -Text 'Load Custom Config File' -Command {
        if ($state.NoRun) {
            & $reloadGuiConfigs
            & $rebuildGuiScanMenu
            return
        }
        $dialog = New-Object System.Windows.Forms.OpenFileDialog
        $dialog.Filter = 'XML Files (*.xml)|*.xml|All Files (*.*)|*.*'
        if ($dialog.ShowDialog() -eq 'OK') {
            try {
                $document = Import-RemoteScannerConfig -Path $dialog.FileName
                $state.CustomConfigFile = $dialog.FileName
                $state.CustomConfigDocument = $document
                $state.ConfigStamps['CustomConfigFile'] = Get-RemoteScannerConfigStamp -Path $dialog.FileName
                $state.ConfigErrors['CustomConfigFile'] = $null
                & $reloadGuiConfigs
                & $rebuildGuiScanMenu
                $scanNodeLabel.Text = [string]$state.SelectedLabel
            } catch {
                [void][System.Windows.Forms.MessageBox]::Show(
                    $form, "Could not load custom config: $($_.Exception.Message)", 'Config XML Error',
                    [System.Windows.Forms.MessageBoxButtons]::OK,
                    [System.Windows.Forms.MessageBoxIcon]::Error)
            }
        }
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $preferencesMenu -Text 'Edit Custom Checks' -Command {
        $editorResult = Show-RemoteScannerCustomChecksEditor `
            -Path $state.CustomConfigFile -State $state -NoRun:$state.NoRun
        $editorForms = @($editorResult | Where-Object { $_ -is [System.Windows.Forms.Form] })
        if ($state.NoRun -and $editorForms.Count -gt 0) {
            $editorForms[0].Show()
        }
        if (-not $state.NoRun -and $editorResult -eq 'OK') {
            & $reloadGuiConfigs
            & $rebuildGuiScanMenu
        }
    }.GetNewClosure()
    [void]$preferencesMenu.DropDownItems.Add('-')
    Add-RemoteScannerMenuCommand -Menu $preferencesMenu -Text 'Concurrency...' -Command {
        $document = Load-ScannerData -Path $state.DataFile
        $dataNode = $document.DocumentElement.SelectSingleNode('data')
        if (-not $dataNode) {
            $dataNode = $document.CreateElement('data')
            [void]$document.DocumentElement.AppendChild($dataNode)
        }
        $node = $dataNode.SelectSingleNode('concurrency')
        $current = Get-RemoteScannerConcurrency -DataFile $state.DataFile
        $value = [Microsoft.VisualBasic.Interaction]::InputBox('Concurrency:', 'Preferences', [string]$current)
        if ($value) {
            $number = 0
            $valid = [int]::TryParse($value, [ref]$number) -and $number -gt 0
            if (-not $valid) { $number = 1 }
            if (-not $node) {
                $node = $document.CreateElement('concurrency')
                [void]$dataNode.AppendChild($node)
            }
            $node.InnerText = [string]$number
            Save-ScannerData -Document $document -Path $state.DataFile
            if ($valid) {
                $statusLabel.Text = "Concurrency set to $number; Start Scan will process up to $number hosts at a time"
            } else {
                $statusLabel.Text = 'Invalid concurrency; using 1'
                [void][System.Windows.Forms.MessageBox]::Show(
                    $form, 'Concurrency must be a positive whole number. Using 1.',
                    'Preferences', [System.Windows.Forms.MessageBoxButtons]::OK,
                    [System.Windows.Forms.MessageBoxIcon]::Information)
            }
        }
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $helpMenu -Text 'About' -Command {
        [System.Windows.Forms.MessageBox]::Show(
            'RemoteScanner PowerShell 0.1`nCIM/DCOM first, WMI/DCOM fallback.`nXML data file + plug-in checks.',
            'About RemoteScanner', 'OK', 'Information'
        )
    }.GetNewClosure()

    & $reloadGuiConfigs
    & $rebuildGuiScanMenu
    Refresh-RemoteScannerSummary -Grid $summaryGrid -Document $state.Document
    & $updateGuiStatus
    if ($NoRun) {
        $form.Show()
        return $form
    }
    [void][System.Windows.Forms.Application]::Run($form)
}
