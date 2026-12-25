param(
    [Alias('ComputerName')][string[]]$Computer,
    [string]$Check = 'all',
    [string]$DataFile,
    [string]$ConfigFile,
    [switch]$Cli,
    [switch]$Verbose,
    [switch]$NoRun
)

$ErrorActionPreference = 'Stop'
$script:StopRequested = $false
$script:ScannerState = @{ StopRequested = $false }
$script:SummaryFields = @(
    'timestarted', 'networkstatus', 'ipaddress', 'status',
    'field1', 'field2', 'field3', 'successpoints', 'failurepoints'
)

function Resolve-ProjectPath {
    param([string]$Path)
    if ([System.IO.Path]::IsPathRooted($Path)) { return $Path }
    return Join-Path $PSScriptRoot $Path
}

if (-not $DataFile) { $DataFile = Join-Path $PSScriptRoot 'data\RemoteScanner.xml' }
if (-not $ConfigFile) { $ConfigFile = Join-Path $PSScriptRoot 'config\basic.xml' }
$DataFile = Resolve-ProjectPath $DataFile
$ConfigFile = Resolve-ProjectPath $ConfigFile

. (Join-Path $PSScriptRoot 'checks\BasicChecks.ps1')

function New-ScannerDataDocument {
    $doc = New-Object System.Xml.XmlDocument
    $root = $doc.CreateElement('scanner')
    [void]$doc.AppendChild($root)
    $data = $doc.CreateElement('data')
    [void]$root.AppendChild($data)
    $concurrency = $doc.CreateElement('concurrency')
    $concurrency.InnerText = '1'
    [void]$data.AppendChild($concurrency)
    [void]$data.AppendChild($doc.CreateElement('users'))
    [void]$root.AppendChild($doc.CreateElement('scan'))
    return $doc
}

function Load-ScannerData {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return New-ScannerDataDocument }
    $doc = New-Object System.Xml.XmlDocument
    try {
        $doc.Load($Path)
    } catch {
        throw "Not a valid XML data file: $Path"
    }
    if ($doc.DocumentElement.Name -ne 'scanner') {
        throw "Not a RemoteScanner data file: $Path"
    }
    if (-not $doc.DocumentElement.SelectSingleNode('scan')) {
        [void]$doc.DocumentElement.AppendChild($doc.CreateElement('scan'))
    }
    return $doc
}

function Save-ScannerData {
    param([System.Xml.XmlDocument]$Document, [string]$Path)
    $parent = Split-Path -Parent $Path
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        [void](New-Item -ItemType Directory -Path $parent -Force)
    }
    $Document.Save($Path)
}

function Find-ComputerObject {
    param([System.Xml.XmlDocument]$Document, [string]$Computer)
    $scan = $Document.DocumentElement.SelectSingleNode('scan')
    if (-not $scan) { return $null }
    $target = $Computer.ToUpperInvariant()
    foreach ($objectNode in $scan.SelectNodes('object')) {
        if ($objectNode.GetAttribute('name').ToUpperInvariant() -eq $target) {
            return $objectNode
        }
    }
    return $null
}

function Ensure-ComputerObject {
    param([System.Xml.XmlDocument]$Document, [string]$Computer)
    $existing = Find-ComputerObject -Document $Document -Computer $Computer
    if ($existing) { return $existing }
    $scan = $Document.DocumentElement.SelectSingleNode('scan')
    if (-not $scan) {
        $scan = $Document.CreateElement('scan')
        [void]$Document.DocumentElement.AppendChild($scan)
    }
    $objectNode = $Document.CreateElement('object')
    $objectNode.SetAttribute('name', $Computer.ToUpperInvariant())
    [void]$scan.AppendChild($objectNode)
    [void]$objectNode.AppendChild($Document.CreateElement('scan'))
    [void]$objectNode.AppendChild($Document.CreateElement('data'))
    return $objectNode
}

function Add-ScannerEvent {
    param(
        [System.Xml.XmlElement]$ScanNode,
        [string]$Result,
        [string]$Verification,
        [string]$Name,
        [string]$Comment
    )
    $eventNode = $ScanNode.OwnerDocument.CreateElement('event')
    $eventNode.SetAttribute('result', [string]$Result)
    $eventNode.SetAttribute('verification', [string]$Verification)
    $eventNode.SetAttribute('name', [string]$Name)
    $eventNode.SetAttribute('resultcomment', [string]$Comment)
    [void]$ScanNode.AppendChild($eventNode)
}

function Write-ScanEvents {
    param(
        [System.Xml.XmlElement]$ObjectNode,
        [object[]]$Events
    )
    $scanNode = $ObjectNode.SelectSingleNode('scan')
    if (-not $scanNode) {
        $scanNode = $ObjectNode.OwnerDocument.CreateElement('scan')
        [void]$ObjectNode.AppendChild($scanNode)
    }
    while ($scanNode.HasChildNodes) { [void]$scanNode.RemoveChild($scanNode.FirstChild) }

    $variables = @{}
    $success = 0
    $failure = 0
    foreach ($event in $Events) {
        if (-not $event -or -not $event.Result) { continue }
        $result = [string]$event.Result
        $verification = [string]$event.Verification
        $name = [string]$event.Name
        $comment = [string]$event.Comment
        Add-ScannerEvent -ScanNode $scanNode -Result $result `
            -Verification $verification -Name $name -Comment $comment

        if ($event.Variables) {
            foreach ($entry in $event.Variables.GetEnumerator()) {
                $variables[[string]$entry.Key] = [string]$entry.Value
            }
        }
        if ($result -eq 'success' -and @('variable', 'quit') -notcontains $verification) {
            $success++
        }
        if ($result -eq 'failure') { $failure++ }
    }

    $variables['successpoints'] = [string]$success
    $variables['failurepoints'] = [string]$failure
    $variables['timestarted'] = (Get-Date).ToString('g')
    foreach ($field in $script:SummaryFields) {
        if ($variables.ContainsKey($field)) {
            Add-ScannerEvent -ScanNode $scanNode -Result 'information' `
                -Verification 'variable' -Name $field -Comment $variables[$field]
        }
    }
    Add-ScannerEvent -ScanNode $scanNode -Result 'success' `
        -Verification 'quit' -Name 'Finishing' -Comment 'All Done'
}

function Get-ObjectSummary {
    param([System.Xml.XmlElement]$ObjectNode)
    $summary = @{}
    foreach ($field in $script:SummaryFields) { $summary[$field] = '' }
    foreach ($event in $ObjectNode.SelectNodes('scan/event')) {
        if ($event.GetAttribute('verification').ToLowerInvariant() -ne 'variable') { continue }
        $name = $event.GetAttribute('name').ToLowerInvariant()
        if ($summary.ContainsKey($name)) {
            $summary[$name] = $event.GetAttribute('resultcomment')
        }
    }
    return $summary
}

function Invoke-ScanChecks {
    param(
        [string]$Computer,
        [string]$CheckType,
        [hashtable]$Parameters = @{}
    )
    if ($CheckType.ToLowerInvariant() -eq 'all') {
        # Disk notes use field1/field2; run them before the user/uptime checks
        # so the final summary notes retain the logged-on user and uptime.
        $types = @('ping', 'wmi', 'disks', 'computerinfo', 'loggedonuser', 'uptime')
    } else {
        $types = @($CheckType)
    }
    $events = @()
    foreach ($type in $types) {
        if ($script:ScannerState.StopRequested) { break }
        $rawEvents = @(Invoke-RemoteScannerCheck -Computer $Computer -Type $type -Parameters $Parameters)
        $validEvents = @()
        $checkFailed = $false
        foreach ($item in $rawEvents) {
            if ($item -is [hashtable] -and $item.ContainsKey('Result')) {
                $validEvents += $item
                if ([string]$item.Result -eq 'failure') { $checkFailed = $true }
            }
        }
        $events += $validEvents

        # All Basic Scan is a pipeline: ping must succeed, then WMI
        # authentication must succeed, before the remaining checks run.
        if ($type.ToLowerInvariant() -in @('ping', 'wmi')) {
            if ($validEvents.Count -eq 0) {
                $events += New-BasicCheckEvent -Result 'failure' -Verification $type.ToLowerInvariant() `
                    -Name $type -Comment 'Check returned no result'
                break
            }
            if ($checkFailed) { break }
        }
    }
    return $events
}

function Invoke-RemoteScannerAccessPrecheck {
    param([Parameter(Mandatory = $true)][string]$Computer)

    # Individual remote checks are gated by reachability and C$ access.
    # Successful prechecks are internal only; they do not add summary points.
    $pingResult = Invoke-BasicPingCheck -Computer $Computer -Fast
    if (-not $pingResult -or [string]$pingResult['Result'] -ne 'success') {
        if ($pingResult) { return $pingResult }
        return New-BasicCheckEvent -Result 'failure' -Verification 'pingcomputer' `
            -Name $Computer -Comment 'Ping returned no result'
    }

    $sharePath = "\\$Computer\C$"
    $accessible = $false
    try { $accessible = Test-Path -LiteralPath $sharePath -ErrorAction Stop } catch { $accessible = $false }
    if (-not $accessible) {
        $accessVariables = @{ status = "C$ not accessible: $sharePath" }
        if ($pingResult -is [hashtable] -and $pingResult.ContainsKey('Variables')) {
            $pingVariables = $pingResult['Variables']
            foreach ($key in @('networkstatus', 'ipaddress')) {
                if ($pingVariables.ContainsKey($key)) { $accessVariables[$key] = $pingVariables[$key] }
            }
        }
        return New-BasicCheckEvent -Result 'failure' -Verification 'remoteaccess' `
            -Name 'C$ access' -Comment "Cannot access $sharePath" -Variables $accessVariables
    }
    return @()
}

function Invoke-ScanForComputer {
    param(
        [string]$Computer,
        [string]$CheckType,
        [string]$DataFile,
        [hashtable]$Parameters = @{}
    )
    $document = Load-ScannerData -Path $DataFile
    $objectNode = Ensure-ComputerObject -Document $document -Computer $Computer
    $normalizedCheck = $CheckType.ToLowerInvariant()
    $events = @()
    if ($normalizedCheck -notin @('all', 'ping', 'wmi')) {
        $accessEvents = @(Invoke-RemoteScannerAccessPrecheck -Computer $Computer)
        if ($accessEvents.Count -gt 0) { $events = $accessEvents }
    }
    if ($events.Count -eq 0) {
        $events = @(Invoke-ScanChecks -Computer $Computer -CheckType $CheckType -Parameters $Parameters)
    }
    Write-ScanEvents -ObjectNode $objectNode -Events $events
    Save-ScannerData -Document $document -Path $DataFile
    return Get-ObjectSummary -ObjectNode $objectNode
}

# CLI mode is also used for real verification of each check.
if ($Cli -or ($Computer -and $Computer.Count -gt 0)) {
    foreach ($computerName in @($Computer)) {
        $summary = Invoke-ScanForComputer -Computer $computerName `
            -CheckType $Check -DataFile $DataFile
        if ($Verbose) { $summary | ConvertTo-Json -Depth 5 }
        $values = @(
            $computerName.ToUpperInvariant(), $summary['networkstatus'],
            $summary['ipaddress'], $summary['status'],
            $summary['successpoints'], $summary['failurepoints']
        )
        ($values -join "`t")
    }
    exit 0
}

. (Join-Path $PSScriptRoot 'lib\Gui.ps1')
if ($NoRun) {
    Show-RemoteScannerGui -DataFile $DataFile -ConfigFile $ConfigFile -NoRun -State $script:ScannerState
} else {
    Show-RemoteScannerGui -DataFile $DataFile -ConfigFile $ConfigFile -State $script:ScannerState
}
