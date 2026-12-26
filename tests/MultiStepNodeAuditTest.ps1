param([switch]$ElevatedAudit)
$ErrorActionPreference = 'Stop'
$errorLog = Join-Path $PSScriptRoot 'MultiStepNodeAuditTest-error.txt'
Remove-Item -LiteralPath $errorLog -Force -ErrorAction SilentlyContinue
$principal = [System.Security.Principal.WindowsPrincipal]::new([System.Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator) -and -not $ElevatedAudit) {
    throw 'Run MultiStepNodeAuditTest.ps1 elevated for the service-running step'
}
$projectRoot = Join-Path $PSScriptRoot '..'
$dataFile = Join-Path $projectRoot 'data\test_multistep_node_audit.xml'
$configFile = Join-Path $projectRoot 'tests\MultiStepCheckConfig.xml'
Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
$result = . (Join-Path $projectRoot 'RemoteScanner.ps1') -DataFile $dataFile -ConfigFile $configFile -NoRun
$form = $result | Where-Object { $_ -is [System.Windows.Forms.Form] } | Select-Object -First 1
if (-not $form) { throw 'No RemoteScanner form returned' }

function Read-MultiStepEvent {
    param($Event)
    if ($Event -is [hashtable]) {
        return [pscustomobject]@{
            Result = [string]$Event['Result']
            Verification = [string]$Event['Verification']
            Name = [string]$Event['Name']
            Comment = [string]$Event['Comment']
        }
    }
    return [pscustomobject]@{
        Result = [string]$Event.Result
        Verification = [string]$Event.Verification
        Name = [string]$Event.Name
        Comment = [string]$Event.Comment
    }
}
function Assert-MultiStepScenario {
    param([string]$ScenarioName, [array]$Steps, $Events, [switch]$ExpectFailure, [int]$FailureIndex = -1)
    $records = @($Events | ForEach-Object { Read-MultiStepEvent -Event $_ })
    $records | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $PSScriptRoot 'MultiStepNodeAuditTest-last-events.json')
    $Steps | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $PSScriptRoot 'MultiStepNodeAuditTest-last-steps.json')
    Write-Host "Scenario $ScenarioName returned $($records.Count) events"
    foreach ($record in $records) {
        $comment = [string]$record.Comment
        if ($comment.Length -gt 100) { $comment = $comment.Substring(0, 100) + '...' }
        Write-Host "  $($record.Verification) => $($record.Result): $comment"
    }
    if ($ExpectFailure) {
        $expectedCount = $FailureIndex + 1
        if ($records.Count -ne $expectedCount) {
            throw "$ScenarioName expected $expectedCount events through the failing step, got $($records.Count)"
        }
        for ($index = 0; $index -lt $FailureIndex; $index++) {
            if (-not ($records[$index].Result -ieq 'success')) {
                throw "$ScenarioName step $index failed before the expected failure"
            }
        }
        if (-not ($records[$FailureIndex].Result -ieq 'failure')) {
            throw "$ScenarioName expected the selected step to fail"
        }
    } else {
        if ($records.Count -ne $Steps.Count) {
            throw "$ScenarioName expected $($Steps.Count) successful events, got $($records.Count)"
        }
        foreach ($record in $records) {
            if (-not ($record.Result -ieq 'success')) {
                throw "$ScenarioName step $($record.Verification) returned $($record.Result)"
            }
        }
    }
    return [pscustomobject]@{ Scenario = $ScenarioName; Steps = $Steps; Events = $records; Pass = $true }
}
function Get-RandomStepOrder {
    param([array]$Steps)
    $copy = @($Steps.Clone())
    for ($index = $copy.Count - 1; $index -gt 0; $index--) {
        $other = Get-Random -Maximum ($index + 1)
        $temporary = $copy[$index]
        $copy[$index] = $copy[$other]
        $copy[$other] = $temporary
    }
    return $copy
}

$root = Join-Path $env:TEMP "MultiStepNodeAudit_$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $root -Force
$existingFile = Join-Path $root 'existing.txt'
Set-Content -LiteralPath $existingFile -Value 'RemoteScanner multi-step fixture'
$missingFile = Join-Path $root 'missing.txt'
$regKey = 'HKCU:\RemoteScannerNodeAuditMulti'
$null = New-Item -Path $regKey -Force
Set-ItemProperty -Path $regKey -Name 'StringValue' -Value 'actual-value' -Type String -Force
$serviceName = 'RemoteRegistry'
$serviceInfo = Get-CimInstance Win32_Service -Filter "Name='$serviceName'" -ErrorAction SilentlyContinue
if (-not $serviceInfo) { throw 'RemoteRegistry service was not found' }
$originalServiceState = [string]$serviceInfo.State
$originalServiceMode = [string]$serviceInfo.StartMode
$modeChanged = $false
try {
    if ($originalServiceMode -ieq 'Disabled') {
        $null = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type servicesetstartmode -Parameters @{ service = $serviceName; startmode = 'manual' }
        $modeChanged = $true
    }
    $startEvent = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type servicestart -Parameters @{ service = $serviceName }
    if ($startEvent.Result -ine 'success') { throw "Could not start ${serviceName}: $($startEvent.Comment)" }
    $runningEvent = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type servicestate -Parameters @{ service = $serviceName; state = 'Running' }
    if ($runningEvent.Result -ine 'success') { throw "Service-running precheck failed: $($runningEvent.Comment)" }

    $safeSteps = @(
        @{ type = 'ping' },
        @{ type = 'wmi' },
        @{ type = 'registrykeyexists'; keypath = $regKey },
        @{ type = 'fileexists'; path = $existingFile },
        @{ type = 'servicestate'; service = $serviceName; state = 'Running' }
    )
    $scenarioResults = @()
    $script:ScannerState.StopRequested = $false
    $deterministicJson = ConvertTo-Json -InputObject $safeSteps -Depth 5 -Compress
    $deterministicEvents = @(Invoke-ScanChecks -Computer $env:COMPUTERNAME -CheckType 'multistep' -Parameters @{ stepsJson = $deterministicJson })
    $scenarioResults += Assert-MultiStepScenario -ScenarioName 'deterministic-ping-auth-registry-file-service' -Steps $safeSteps -Events $deterministicEvents

    $randomSuccessSteps = @(Get-RandomStepOrder -Steps $safeSteps)
    $script:ScannerState.StopRequested = $false
    $randomSuccessJson = ConvertTo-Json -InputObject $randomSuccessSteps -Depth 5 -Compress
    $randomSuccessEvents = @(Invoke-ScanChecks -Computer $env:COMPUTERNAME -CheckType 'multistep' -Parameters @{ stepsJson = $randomSuccessJson })
    $scenarioResults += Assert-MultiStepScenario -ScenarioName 'random-success-order' -Steps $randomSuccessSteps -Events $randomSuccessEvents

    $missingStep = @{ name = 'RandomMissingFile'; type = 'fileexists'; path = $missingFile }
    $randomFailureSteps = @($safeSteps) + $missingStep
    $randomFailureSteps = @(Get-RandomStepOrder -Steps $randomFailureSteps)
    $failureIndex = -1
    for ($index = 0; $index -lt $randomFailureSteps.Count; $index++) {
        if ($randomFailureSteps[$index].name -eq 'RandomMissingFile') { $failureIndex = $index; break }
    }
    if ($failureIndex -lt 0) { throw 'Could not locate the random failing step' }
    $script:ScannerState.StopRequested = $false
    $randomFailureJson = ConvertTo-Json -InputObject $randomFailureSteps -Depth 5 -Compress
    $randomFailureEvents = @(Invoke-ScanChecks -Computer $env:COMPUTERNAME -CheckType 'multistep' -Parameters @{ stepsJson = $randomFailureJson })
    $scenarioResults += Assert-MultiStepScenario -ScenarioName 'random-stop-on-file-failure' -Steps $randomFailureSteps -Events $randomFailureEvents -ExpectFailure -FailureIndex $failureIndex

    $allSteps = @(
        @{ type = 'ping' },
        @{ type = 'wmi' },
        @{ type = 'disks' },
        @{ type = 'computerinfo' },
        @{ type = 'loggedonuser' },
        @{ type = 'uptime' }
    )
    $script:ScannerState.StopRequested = $false
    $allSuccessEvents = @(Invoke-ScanChecks -Computer $env:COMPUTERNAME -CheckType 'all' -Parameters @{})
    $scenarioResults += Assert-MultiStepScenario -ScenarioName 'all-local-pipeline' -Steps $allSteps -Events $allSuccessEvents
    $script:ScannerState.StopRequested = $false
    $allFailureEvents = @(Invoke-ScanChecks -Computer 'remote-scanner-no-such-host.invalid' -CheckType 'all' -Parameters @{})
    $scenarioResults += Assert-MultiStepScenario -ScenarioName 'all-invalid-host-stop' -Steps $allSteps -Events $allFailureEvents -ExpectFailure -FailureIndex 0

    $nodesPath = Join-Path $projectRoot 'docs\checks\nodes.json'
    $nodesDocument = Get-Content -LiteralPath $nodesPath -Raw | ConvertFrom-Json
    for ($nodeIndex = 0; $nodeIndex -lt $nodesDocument.nodes.Count; $nodeIndex++) {
        $node = $nodesDocument.nodes[$nodeIndex]
        if ($node.type -eq 'multistep') {
            $node.audit = 'success=success (deterministic and random success); failure=failure (random stop-on-file-failure); pass=True; see multistep-audit.md'
        } elseif ($node.type -eq 'all') {
            $node.audit = 'success=success (all local pipeline); failure=failure (invalid host stopped at ping); pass=True; see multistep-audit.md'
        }
    }
    $nodesDocument | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $nodesPath

    $scenarioResults | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $projectRoot 'docs\checks\multistep-audit.json')
    $markdown = @('# Multi-step node audit', '', 'Real `Invoke-ScanChecks` executions; each scenario verifies event count and result order.', '')
    foreach ($scenario in $scenarioResults) {
        $markdown += "## $($scenario.Scenario)", ''
        $markdown += '| Step result | Verification | Comment |', '|---|---|---|'
        foreach ($event in $scenario.Events) {
            $line = '| {0} | {1} | {2} |' -f $event.Result, $event.Verification, ($event.Comment -replace '[|\r\n]+', ' ')
            $markdown += $line
        }
        $markdown += '', '**Pass: True**', ''
    }
    $markdown | Set-Content -LiteralPath (Join-Path $projectRoot 'docs\checks\multistep-audit.md')
    Remove-Item -LiteralPath $errorLog -Force -ErrorAction SilentlyContinue
    Write-Host 'Multi-step node audit: success'
} catch {
    $_ | Out-String | Set-Content -LiteralPath $errorLog
    throw
} finally {
    if ($modeChanged) {
        $restoreMode = $originalServiceMode
        if ($restoreMode -ieq 'Auto') { $restoreMode = 'Automatic' }
        $null = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type servicesetstartmode -Parameters @{ service = $serviceName; startmode = $restoreMode }
    }
    if ($originalServiceState -eq 'Running') {
        $null = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type servicestart -Parameters @{ service = $serviceName }
    } else {
        $null = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type servicestop -Parameters @{ service = $serviceName }
    }
    Remove-Item -Path $regKey -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
    $form.Close()
    $form.Dispose()
}
