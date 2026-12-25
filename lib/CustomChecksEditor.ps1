Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

function ConvertTo-RemoteScannerCustomParameters {
    param([System.Xml.XmlElement]$CheckNode)
    $lines = @()
    foreach ($attribute in @($CheckNode.Attributes)) {
        if ($attribute.Name -notin @('name', 'type', 'description')) {
            $lines += "$($attribute.Name)=$($attribute.Value)"
        }
    }
    return $lines -join "`r`n"
}

function ConvertFrom-RemoteScannerCustomParameters {
    param([string]$Text)
    $parameters = @{}
    foreach ($line in ($Text -split '\r?\n|;')) {
        $line = $line.Trim()
        if ($line.Length -eq 0) { continue }
        $separator = $line.IndexOf('=')
        if ($separator -lt 1) { throw "Invalid parameter line (expected name=value): $line" }
        $name = $line.Substring(0, $separator).Trim()
        if ($name -in @('name', 'type', 'description')) {
            throw "Use the dedicated column for $name"
        }
        $parameters[$name] = $line.Substring($separator + 1)
    }
    return $parameters
}

function Add-RemoteScannerCustomCheckRow {
    param(
        [System.Windows.Forms.DataGridView]$Grid,
        [string]$GroupName,
        [System.Xml.XmlElement]$CheckNode,
        [hashtable]$Tag = @{}
    )
    $row = New-Object System.Windows.Forms.DataGridViewRow
    $row.CreateCells($Grid)
    $tag['GroupName'] = $GroupName
    $row.Tag = $tag
    $row.Cells[0].Value = $GroupName
    if ($null -ne $CheckNode) {
        $row.Cells[1].Value = $CheckNode.GetAttribute('name')
        $row.Cells[2].Value = $CheckNode.GetAttribute('type')
        $row.Cells[3].Value = $CheckNode.GetAttribute('description')
        $row.Cells[4].Value = ConvertTo-RemoteScannerCustomParameters -CheckNode $CheckNode
    } else {
        $row.Cells[1].Value = 'New Custom Check'
        $row.Cells[2].Value = 'fileexists'
        $row.Cells[3].Value = ''
        $row.Cells[4].Value = 'path=C:\Windows'
    }
    [void]$Grid.Rows.Add($row)
}

function Save-RemoteScannerCustomCheckRow {
    param([System.Windows.Forms.DataGridViewRow]$Row)
    $tag = $Row.Tag
    if (-not $tag -or $tag['Deleted']) { return }
    $name = [string]$Row.Cells[1].Value
    $type = [string]$Row.Cells[2].Value
    if ([string]::IsNullOrWhiteSpace($name)) { throw 'Check name is required' }
    if ([string]::IsNullOrWhiteSpace($type)) { throw 'Check type is required' }
    $description = [string]$Row.Cells[3].Value
    $parameters = ConvertFrom-RemoteScannerCustomParameters -Text ([string]$Row.Cells[4].Value)
    $checkNode = $tag['CheckNode']
    $document = $tag['Document']
    if ($null -eq $checkNode) {
        $groupNode = $tag['GroupNode']
        if ($null -eq $groupNode) { throw 'No target group for the new check' }
        $checkNode = $document.CreateElement('check')
        [void]$groupNode.AppendChild($checkNode)
        $tag['CheckNode'] = $checkNode
    }
    foreach ($attribute in @($checkNode.Attributes)) {
        $checkNode.RemoveAttribute($attribute.Name)
    }
    $checkNode.SetAttribute('name', $name)
    $checkNode.SetAttribute('type', $type)
    if (-not [string]::IsNullOrWhiteSpace($description)) {
        $checkNode.SetAttribute('description', $description)
    }
    foreach ($key in $parameters.Keys) {
        $checkNode.SetAttribute($key, [string]$parameters[$key])
    }
}

function Show-RemoteScannerCustomChecksEditor {
    param(
        [string]$Path,
        [hashtable]$State,
        [switch]$NoRun
    )

    if (Test-Path -LiteralPath $Path) {
        $document = Import-RemoteScannerConfig -Path $Path
    } else {
        $document = New-Object System.Xml.XmlDocument
        $root = $document.CreateElement('scanner')
        [void]$document.AppendChild($root)
        [void]$root.AppendChild($document.CreateElement('groups'))
    }
    $groupsNode = $document.DocumentElement.SelectSingleNode('groups')
    if (-not $groupsNode) {
        $groupsNode = $document.CreateElement('groups')
        [void]$document.DocumentElement.AppendChild($groupsNode)
    }

    $form = New-Object System.Windows.Forms.Form
    $form.Text = 'Custom Checks Editor'
    $form.Width = 1200
    $form.Height = 700
    $form.StartPosition = 'CenterParent'

    $layout = New-Object System.Windows.Forms.TableLayoutPanel
    $layout.Dock = 'Fill'
    $layout.ColumnCount = 1
    $layout.RowCount = 2
    [void]$layout.RowStyles.Add([System.Windows.Forms.RowStyle]::new([System.Windows.Forms.SizeType]::Percent, 90))
    [void]$layout.RowStyles.Add([System.Windows.Forms.RowStyle]::new([System.Windows.Forms.SizeType]::Percent, 10))
    [void]$form.Controls.Add($layout)

    $grid = New-Object System.Windows.Forms.DataGridView
    $grid.Name = 'CustomChecksGrid'
    $grid.Dock = 'Fill'
    $grid.AllowUserToAddRows = $false
    $grid.AllowUserToDeleteRows = $false
    $grid.RowHeadersVisible = $false
    $grid.MultiSelect = $false
    $columns = @(
        @{ Name = 'Group'; Header = 'Group (read-only)'; ReadOnly = $true; Width = 160 },
        @{ Name = 'Name'; Header = 'Check Name'; ReadOnly = $false; Width = 220 },
        @{ Name = 'Type'; Header = 'Check Type'; ReadOnly = $false; Width = 160 },
        @{ Name = 'Description'; Header = 'Description'; ReadOnly = $false; Width = 260 },
        @{ Name = 'Parameters'; Header = 'Parameters (one name=value per line)'; ReadOnly = $false; Width = 420 }
    )
    foreach ($definition in $columns) {
        $column = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
        $column.Name = $definition.Name
        $column.HeaderText = $definition.Header
        $column.ReadOnly = $definition.ReadOnly
        $column.Width = $definition.Width
        [void]$grid.Columns.Add($column)
    }
    [void]$layout.Controls.Add($grid, 0, 0)

    $panel = New-Object System.Windows.Forms.Panel
    $panel.Dock = 'Fill'
    [void]$layout.Controls.Add($panel, 0, 1)
    $buttons = @(
        @{ Text = 'Add Check'; Left = 10 },
        @{ Text = 'Delete Selected'; Left = 120 },
        @{ Text = 'Save XML'; Left = 260 },
        @{ Text = 'Cancel'; Left = 370 }
    )
    $createdButtons = @{}
    foreach ($definition in $buttons) {
        $button = New-Object System.Windows.Forms.Button
        $button.Text = $definition.Text
        $button.Left = $definition.Left
        $button.Top = 10
        $button.Width = 140
        [void]$panel.Controls.Add($button)
        $createdButtons[$definition.Text] = $button
    }

    foreach ($groupNode in $document.SelectNodes('//group')) {
        $groupName = $groupNode.GetAttribute('name')
        foreach ($checkNode in $groupNode.SelectNodes('check')) {
            $tag = @{ Document = $document; GroupNode = $groupNode; CheckNode = $checkNode }
            Add-RemoteScannerCustomCheckRow -Grid $grid -GroupName $groupName `
                -CheckNode $checkNode -Tag $tag
        }
    }

    $createdButtons['Add Check'].add_Click({
        $groupNodes = @($document.DocumentElement.SelectNodes('groups/group'))
        if ($groupNodes.Count -eq 0) {
            $groupNode = $document.CreateElement('group')
            $groupNode.SetAttribute('name', 'Custom Checks')
            [void]$groupsNode.AppendChild($groupNode)
        } else {
            $groupNode = $groupNodes[0]
        }
        $checkNode = $document.CreateElement('check')
        $checkNode.SetAttribute('name', 'New Custom Check')
        $checkNode.SetAttribute('type', 'fileexists')
        $checkNode.SetAttribute('path', 'C:\Windows')
        [void]$groupNode.AppendChild($checkNode)
        $tag = @{ Document = $document; GroupNode = $groupNode; CheckNode = $checkNode }
        Add-RemoteScannerCustomCheckRow -Grid $grid -GroupName $groupNode.GetAttribute('name') `
            -CheckNode $checkNode -Tag $tag
    }.GetNewClosure())

    $createdButtons['Delete Selected'].add_Click({
        $rows = @($grid.SelectedRows)
        if ($rows.Count -eq 0 -and $grid.CurrentRow) { $rows += $grid.CurrentRow }
        foreach ($row in $rows) {
            if ($row.IsNewRow) { continue }
            $tag = $row.Tag
            if ($tag -and $tag['CheckNode']) {
                $node = $tag['CheckNode']
                if ($node.ParentNode) { [void]$node.ParentNode.RemoveChild($node) }
            }
            $grid.Rows.Remove($row)
        }
    }.GetNewClosure())

    $createdButtons['Save XML'].add_Click({
        try {
            foreach ($row in $grid.Rows) {
                if (-not $row.IsNewRow) { Save-RemoteScannerCustomCheckRow -Row $row }
            }
            $document.Save($Path)
            $validated = Import-RemoteScannerConfig -Path $Path
            $State.CustomConfigFile = $Path
            $State.CustomConfigDocument = $validated
            $State.ConfigStamps['CustomConfigFile'] = Get-RemoteScannerConfigStamp -Path $Path
            $State.ConfigErrors['CustomConfigFile'] = $null
            $form.DialogResult = 'OK'
            $form.Close()
        } catch {
            $message = "Could not save custom checks: $($_.Exception.Message)"
            if ($State.NoRun) {
                Write-Host $message
            } else {
                [void][System.Windows.Forms.MessageBox]::Show(
                    $form, $message, 'Custom Checks Editor',
                    [System.Windows.Forms.MessageBoxButtons]::OK,
                    [System.Windows.Forms.MessageBoxIcon]::Error)
            }
        }
    }.GetNewClosure())

    $createdButtons['Cancel'].add_Click({
        $form.DialogResult = 'Cancel'
        $form.Close()
    }.GetNewClosure())

    if ($NoRun) { return $form }
    return [string]$form.ShowDialog()
}
