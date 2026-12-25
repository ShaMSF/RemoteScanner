Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName Microsoft.VisualBasic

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
        $row.Cells[0].Value = $false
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
        # Preserve the original scanner selection convention: a clean scan is
        # left unselected; a scan with failures remains selected.
        $row.Cells[0].Value = ($Summary['failurepoints'] -ne '0')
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

function Show-RemoteScannerGui {
    param([string]$DataFile, [string]$ConfigFile, [switch]$NoRun)

    # GetNewClosure() creates a new script module for $script: variables.
    # A shared hashtable keeps GUI state and Stop Scan consistent across
    # event-handler closures.
    $state = $script:ScannerState
    $state.SelectedCheck = 'all'
    $state.SelectedLabel = 'All Basic Checks'
    $state.Scanning = $false
    $state.StopRequested = $false
    $state.DataFile = $DataFile
    $state.ConfigFile = $ConfigFile
    $state.Document = Load-ScannerData -Path $DataFile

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
    $summaryGrid.SelectionMode = 'FullRowSelect'
    $summaryGrid.MultiSelect = $false
    $selectColumn = New-Object System.Windows.Forms.DataGridViewCheckBoxColumn
    $selectColumn.Name = 'Select'
    $selectColumn.HeaderText = 'Selection'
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

    # Tool strip with the same start/stop and selected-node concepts.
    $toolStrip = New-Object System.Windows.Forms.ToolStrip
    $toolStrip.GripStyle = 'Hidden'
    $startButton = New-Object System.Windows.Forms.ToolStripButton
    $startButton.Text = 'Start Scan'
    $stopButton = New-Object System.Windows.Forms.ToolStripButton
    $stopButton.Text = 'Stop Scan'
    $scanNodeLabel = New-Object System.Windows.Forms.ToolStripLabel
    $scanNodeLabel.Text = 'Scan node: All Basic Checks'
    [void]$toolStrip.Items.Add($startButton)
    [void]$toolStrip.Items.Add($stopButton)
    [void]$toolStrip.Items.Add($scanNodeLabel)

    $statusStrip = New-Object System.Windows.Forms.StatusStrip
    $statusLabel = New-Object System.Windows.Forms.ToolStripStatusLabel
    $statusLabel.Text = "Ready - Data: $state.DataFile"
    [void]$statusStrip.Items.Add($statusLabel)

    # Add the fill panel first, then docked strips, so WinForms lays them out.
    [void]$form.Controls.Add($table)
    [void]$form.Controls.Add($toolStrip)
    [void]$form.Controls.Add($menuStrip)
    [void]$form.Controls.Add($statusStrip)

    $updateGuiStatus = {
        $statusLabel.Text = "Ready - Records: $($summaryGrid.Rows.Count) - Data: $state.DataFile"
    }.GetNewClosure()

    $rebuildGuiScanMenu = {
        $scanMenu.DropDownItems.Clear()
        Add-RemoteScannerMenuCommand -Menu $scanMenu -Text 'Start Scan' -Command {
            $startButton.PerformClick()
        }.GetNewClosure()
        Add-RemoteScannerMenuCommand -Menu $scanMenu -Text 'Stop Scan' -Command {
            $state.StopRequested = $true
            $statusLabel.Text = 'Stop requested'
        }.GetNewClosure()
        [void]$scanMenu.DropDownItems.Add('-')
        if (-not (Test-Path -LiteralPath $state.ConfigFile)) { return }
        $config = New-Object System.Xml.XmlDocument
        $config.Load($state.ConfigFile)
        foreach ($group in $config.SelectNodes('//group')) {
            $groupItem = New-RemoteScannerMenuItem -Text $group.GetAttribute('name')
            foreach ($check in $group.SelectNodes('check')) {
                $checkItem = New-RemoteScannerMenuItem -Text $check.GetAttribute('name')
                $checkItem.Tag = $check.GetAttribute('type')
                $checkItem.add_Click({
                    param($sender, $eventArgs)
                    $state.SelectedCheck = [string]$sender.Tag
                    $state.SelectedLabel = [string]$sender.Text
                    $scanNodeLabel.Text = "Scan node: $($sender.Text)"
                    $statusLabel.Text = "Selected: $($sender.Text)"
                }.GetNewClosure())
                [void]$groupItem.DropDownItems.Add($checkItem)
            }
            [void]$scanMenu.DropDownItems.Add($groupItem)
        }
    }.GetNewClosure()

    # Start/Stop scan handlers.
    $startButton.add_Click({
        param($sender, $eventArgs)
        if ($state.Scanning) { return }
        $targets = @()
        foreach ($row in $summaryGrid.Rows) {
            if ($row.IsNewRow) { continue }
            $selected = $row.Cells[0].Value
            if ($selected -eq $true -or [string]$selected -eq 'True') {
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
            foreach ($target in $targets) {
                $state.StopRequested = $false
                $statusLabel.Text = "Scanning $target with $state.SelectedLabel..."
                $summary = Invoke-ScanForComputer -Computer $target `
                    -CheckType $state.SelectedCheck -DataFile $state.DataFile
                Update-RemoteScannerSummaryRow -Grid $summaryGrid `
                    -Computer $target -Summary $summary
                if ($state.StopRequested) { break }
            }
        } finally {
            $state.Scanning = $false
            $form.UseWaitCursor = $false
            & $updateGuiStatus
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

    # File menu commands.
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'New Data File...' -Command {
        $state.Document = New-ScannerDataDocument
        Save-ScannerData -Document $state.Document -Path $state.DataFile
        Refresh-RemoteScannerSummary -Grid $summaryGrid -Document $state.Document
        & $updateGuiStatus
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Open Data File...' -Command {
        $dialog = New-Object System.Windows.Forms.OpenFileDialog
        $dialog.Filter = 'XML Files (*.xml)|*.xml|All Files (*.*)|*.*'
        if ($dialog.ShowDialog() -eq 'OK') {
            $state.DataFile = $dialog.FileName
            $state.Document = Load-ScannerData -Path $state.DataFile
            Refresh-RemoteScannerSummary -Grid $summaryGrid -Document $state.Document
            & $updateGuiStatus
        }
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Open Config File...' -Command {
        $dialog = New-Object System.Windows.Forms.OpenFileDialog
        $dialog.Filter = 'XML Files (*.xml)|*.xml|All Files (*.*)|*.*'
        if ($dialog.ShowDialog() -eq 'OK') {
            $state.ConfigFile = $dialog.FileName
            $scanNodeLabel.Text = "Config: $state.ConfigFile"
            & $rebuildGuiScanMenu
        }
    }.GetNewClosure()
    [void]$fileMenu.DropDownItems.Add('-')
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Open Computer...' -Command {
        $name = [Microsoft.VisualBasic.Interaction]::InputBox('Computer name:', 'Open Computer', '')
        if ($name) {
            $document = Load-ScannerData -Path $state.DataFile
            $null = Ensure-ComputerObject -Document $document -Computer $name
            Save-ScannerData -Document $document -Path $state.DataFile
            $state.Document = $document
            Refresh-RemoteScannerSummary -Grid $summaryGrid -Document $document
            & $updateGuiStatus
        }
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Select All' -Command {
        foreach ($row in $summaryGrid.Rows) {
            if (-not $row.IsNewRow) { $row.Cells[0].Value = $true }
        }
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Invert Selection' -Command {
        foreach ($row in $summaryGrid.Rows) {
            if (-not $row.IsNewRow) { $row.Cells[0].Value = -not [bool]$row.Cells[0].Value }
        }
    }.GetNewClosure()
    [void]$fileMenu.DropDownItems.Add('-')
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Delete All' -Command {
        $summaryGrid.Rows.Clear()
        $detailGrid.Rows.Clear()
        & $updateGuiStatus
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $fileMenu -Text 'Close' -Command {
        $form.Close()
    }.GetNewClosure()

    Add-RemoteScannerMenuCommand -Menu $preferencesMenu -Text 'Concurrency...' -Command {
        $document = Load-ScannerData -Path $state.DataFile
        $node = $document.DocumentElement.SelectSingleNode('data/concurrency')
        $current = if ($node) { $node.InnerText } else { '1' }
        $value = [Microsoft.VisualBasic.Interaction]::InputBox('Concurrency:', 'Preferences', $current)
        if ($value) {
            if (-not $node) {
                $node = $document.CreateElement('concurrency')
                [void]$document.DocumentElement.SelectSingleNode('data').AppendChild($node)
            }
            $node.InnerText = $value
            Save-ScannerData -Document $document -Path $state.DataFile
            $statusLabel.Text = "Concurrency set to $value (GUI scans are sequential in this start)"
        }
    }.GetNewClosure()
    Add-RemoteScannerMenuCommand -Menu $helpMenu -Text 'About' -Command {
        [System.Windows.Forms.MessageBox]::Show(
            'RemoteScanner PowerShell 0.1`nCIM/DCOM first, WMI/DCOM fallback.`nXML data file + plug-in checks.',
            'About RemoteScanner', 'OK', 'Information'
        )
    }.GetNewClosure()

    & $rebuildGuiScanMenu
    Refresh-RemoteScannerSummary -Grid $summaryGrid -Document $state.Document
    & $updateGuiStatus
    if ($NoRun) {
        $form.Show()
        return $form
    }
    [void][System.Windows.Forms.Application]::Run($form)
}
