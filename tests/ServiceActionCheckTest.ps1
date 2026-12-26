$ErrorActionPreference = 'Stop'
$log = Join-Path $env:TEMP 'ServiceActionCheckTest.log'
Start-Transcript -Path $log -Force | Out-Null
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$serviceName = 'RemoteRegistry'
$original = Get-CimInstance Win32_Service -Filter "Name='$serviceName'" -ErrorAction SilentlyContinue
if (-not $original) { throw 'RemoteRegistry service was not found' }
$originalStartMode = [string]$original.StartMode
$originalState = [string]$original.State
Write-Host "Original service state: $originalState; start mode: $originalStartMode"
try {
    if ($originalState -eq 'Running') {
        $initialStop = Invoke-BasicServiceActionCheck -Computer $env:COMPUTERNAME -ServiceName $serviceName -Action 'stop'
        Write-Host "Initial stop result: $($initialStop.Result) $($initialStop.Comment)"
        if ($initialStop.Result -ne 'success') { throw 'Initial service stop did not succeed' }
    }

    $manual = Invoke-BasicServiceActionCheck -Computer $env:COMPUTERNAME -ServiceName $serviceName `
        -Action 'setstartmode' -StartMode 'manual'
    Write-Host "Set manual result: $($manual.Result) $($manual.Comment)"
    if ($manual.Result -ne 'success') { throw 'Could not set service to manual' }

    $start = Invoke-BasicServiceActionCheck -Computer $env:COMPUTERNAME -ServiceName $serviceName -Action 'start'
    Write-Host "Service start result: $($start.Result) $($start.Comment)"
    if ($start.Result -ne 'success') { throw 'Service start did not succeed' }

    $stop = Invoke-BasicServiceActionCheck -Computer $env:COMPUTERNAME -ServiceName $serviceName -Action 'stop'
    Write-Host "Service stop result: $($stop.Result) $($stop.Comment)"
    if ($stop.Result -ne 'success') { throw 'Service stop did not succeed' }

    $mode = Invoke-BasicServiceActionCheck -Computer $env:COMPUTERNAME -ServiceName $serviceName `
        -Action 'setstartmode' -StartMode 'disabled'
    Write-Host "Service start-mode result: $($mode.Result) $($mode.Comment)"
    if ($mode.Result -ne 'success') { throw 'Service start-mode change did not succeed' }

    $cimService = Get-CimInstance Win32_Service -Filter "Name='$serviceName'" -ErrorAction SilentlyContinue
    Write-Host "Service start mode after change: $($cimService.StartMode)"
    if ($cimService.StartMode -ne 'Disabled') { throw 'Service start mode was not changed' }

    $restore = Invoke-BasicServiceActionCheck -Computer $env:COMPUTERNAME -ServiceName $serviceName `
        -Action 'setstartmode' -StartMode $originalStartMode
    Write-Host "Service start-mode restore result: $($restore.Result) $($restore.Comment)"
    if ($restore.Result -ne 'success') { throw 'Service start mode could not be restored' }
} finally {
    if ($originalState -eq 'Running') {
        $restoreState = Invoke-BasicServiceActionCheck -Computer $env:COMPUTERNAME -ServiceName $serviceName -Action 'start'
        Write-Host "Original state restore result: $($restoreState.Result) $($restoreState.Comment)"
    }
    $current = Get-CimInstance Win32_Service -Filter "Name='$serviceName'" -ErrorAction SilentlyContinue
    if ($current -and [string]$current.StartMode -ne $originalStartMode) {
        $null = Invoke-CimMethod -InputObject $current -MethodName ChangeStartMode -Arguments @{ StartMode = $originalStartMode }
    }
    Stop-Transcript | Out-Null
}
