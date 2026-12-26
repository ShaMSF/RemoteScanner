$ErrorActionPreference = 'Stop'
$projectRoot = Join-Path $PSScriptRoot '..'
$testComputer = $env:COMPUTERNAME
Write-Host "Test computer: $testComputer"
$configFile = Join-Path $projectRoot 'tests\MultiStepCheckConfig.xml'
$dataFile = Join-Path $projectRoot 'data\test_multistep_results.xml'
$stopDataFile = Join-Path $projectRoot 'data\test_multistep_stop_results.xml'
Remove-Item -LiteralPath $dataFile, $stopDataFile -Force -ErrorAction SilentlyContinue
$result = . (Join-Path $projectRoot 'RemoteScanner.ps1') -DataFile $dataFile `
    -ConfigFile $configFile -NoRun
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
$successItem = $items | Where-Object { $_.Text -eq 'Multi Local Success' } | Select-Object -First 1
$stopItem = $items | Where-Object { $_.Text -eq 'Multi Local Stop' } | Select-Object -First 1
Write-Host "Multi-step success menu item found: $([bool]$successItem)"
Write-Host "Multi-step stop menu item found: $([bool]$stopItem)"
if (-not $successItem -or -not $stopItem) { throw 'Multi-step menu items were not built' }
$successTag = $successItem.Tag
$stopTag = $stopItem.Tag
Write-Host "Success check type: $($successTag['Type'])"
Write-Host "Steps JSON present: $([bool]$successTag['Parameters']['stepsJson'])"
$stepsJsonText = [string]$successTag['Parameters']['stepsJson']
$reusableJsonText = [string]$successTag['Parameters']['reusableChecksJson']
Write-Host "Steps JSON length: $($stepsJsonText.Length)"
Write-Host "Reusable catalog length: $($reusableJsonText.Length)"

$script:ScannerState.StopRequested = $false
$successSummary = Invoke-ScanForComputer -Computer $testComputer -CheckType $successTag['Type'] `
    -DataFile $dataFile -Parameters $successTag['Parameters']
Write-Host "Success summary: $($successSummary | ConvertTo-Json -Compress)"
$script:ScannerState.StopRequested = $false
$stopSummary = Invoke-ScanForComputer -Computer $testComputer -CheckType $stopTag['Type'] `
    -DataFile $stopDataFile -Parameters $stopTag['Parameters']
Write-Host "Stop summary: $($stopSummary | ConvertTo-Json -Compress)"

function Get-TestEvents {
    param([string]$Path, [string]$Computer)
    $document = New-Object System.Xml.XmlDocument
    $document.Load($Path)
    $objectNodes = @($document.SelectNodes('//object') | Where-Object { $_.GetAttribute('name') -ieq $Computer })
    $events = @()
    foreach ($objectNode in $objectNodes) {
        $events += @($objectNode.SelectNodes('./scan/event'))
    }
    return $events
}
$successEvents = @(Get-TestEvents -Path $dataFile -Computer $testComputer)
Write-Host "Success step events: $(($successEvents | ForEach-Object { $_.GetAttribute('verification') + '|' + $_.GetAttribute('name') + '|' + $_.GetAttribute('resultcomment') }) -join ';')"
$successVerifications = @($successEvents | ForEach-Object { $_.GetAttribute('verification') })
$expectedSteps = @('pingcomputer', 'connecttowmi', 'fileexists', 'registrykeyvalue')
$expectedIndex = 0
for ($index = 0; $index -lt $successVerifications.Count -and $expectedIndex -lt $expectedSteps.Count; $index++) {
    if ($successVerifications[$index] -eq $expectedSteps[$expectedIndex]) { $expectedIndex++ }
}
Write-Host "Success steps executed in order: $([bool]($expectedIndex -eq $expectedSteps.Count))"
if ($expectedIndex -ne $expectedSteps.Count) { throw 'Multi-step success sequence did not execute all steps in order' }
if ([string]$successSummary['failurepoints'] -ne '0') { throw 'Success multi-step sequence reported failures' }
$stopEvents = @(Get-TestEvents -Path $stopDataFile -Computer $testComputer)
$stopVerifications = @($stopEvents | ForEach-Object { $_.GetAttribute('verification') })
Write-Host "Stop step events: $($stopVerifications -join ',')"
Write-Host "Stop test registry steps after failure: $(@($stopVerifications | Where-Object { $_ -eq 'registrykeyvalue' }).Count)"
if ($stopVerifications -notcontains 'fileexists') { throw 'Stop sequence did not reach fileexists' }
if ($stopVerifications -contains 'registrykeyvalue') { throw 'Registry step ran after file failure' }
Write-Host "Stop on file failure: True"
if ([string]$stopSummary['failurepoints'] -ne '1') { throw 'Stop sequence did not report one failure' }
$workerDataFile = Join-Path $projectRoot 'data\test_multistep_worker.xml'
Remove-Item -LiteralPath $workerDataFile -Force -ErrorAction SilentlyContinue
$workerParametersJson = $successTag['Parameters'] | ConvertTo-Json -Depth 5 -Compress
& (Join-Path $projectRoot 'lib\ScanWorker.ps1') -WorkerProjectRoot $projectRoot `
    -WorkerDataFile $workerDataFile -WorkerConfigFile $configFile `
    -TargetComputer $testComputer -WorkerCheckType $successTag['Type'] `
    -WorkerParametersJson $workerParametersJson
$workerEvents = @(Get-TestEvents -Path $workerDataFile -Computer $testComputer)
$workerVerifications = @($workerEvents | ForEach-Object { $_.GetAttribute('verification') })
$workerHasFile = $workerVerifications -contains 'fileexists'
$workerHasRegistry = $workerVerifications -contains 'registrykeyvalue'
Write-Host "Worker reusable steps present: $([bool]($workerHasFile -and $workerHasRegistry))"
if (-not $workerHasFile -or -not $workerHasRegistry) { throw 'Worker did not execute the reusable multi-step checks' }
Remove-Item -LiteralPath $workerDataFile -Force -ErrorAction SilentlyContinue
$textParameters = @{
    steps = 'ref=Reusable File Windows'
    reusableChecksJson = $successTag['Parameters']['reusableChecksJson']
}
$textEvents = @(Invoke-ScanChecks -Computer $testComputer -CheckType 'multistep' -Parameters $textParameters)
$textResult = 'no events'
if ($textEvents.Count -gt 0) { $textResult = [string]$textEvents[0].Result }
Write-Host "Text reusable ref result: $textResult"
if ($textResult -ne 'success') { throw 'Text steps did not resolve the reusable ref' }
$form.Close()
Remove-Item -LiteralPath $dataFile, $stopDataFile -Force -ErrorAction SilentlyContinue
