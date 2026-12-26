$ErrorActionPreference = 'Stop'
$projectRoot = Join-Path $PSScriptRoot '..'
$dataFile = Join-Path $projectRoot 'data\test_quit_pipeline_results.xml'
$configFile = Join-Path $projectRoot 'config\basic.xml'
Remove-Item -LiteralPath $dataFile -Force -ErrorAction SilentlyContinue
$result = . (Join-Path $projectRoot 'RemoteScanner.ps1') -DataFile $dataFile -ConfigFile $configFile -NoRun
$form = $result | Where-Object { $_ -is [System.Windows.Forms.Form] } | Select-Object -First 1
if (-not $form) { throw 'No form returned' }
$steps = @(
    [pscustomobject]@{ type = 'quit' },
    [pscustomobject]@{ type = 'ping' }
) | ConvertTo-Json -Compress
$script:ScannerState.StopRequested = $false
$events = @(Invoke-ScanChecks -Computer $env:COMPUTERNAME -CheckType 'multistep' -Parameters @{ stepsJson = $steps })
Write-Host "Quit pipeline event count: $($events.Count)"
foreach ($event in $events) { Write-Host "Event: $($event.Verification) $($event.Result) $($event.Comment)" }
if ($events.Count -ne 1 -or $events[0].Verification -ne 'quit') { throw 'Quit did not stop the pipeline after its own event' }
if (-not $script:ScannerState.StopRequested) { throw 'Quit did not set ScannerState.StopRequested' }
Write-Host 'Quit pipeline stop: success'
$form.Dispose()
