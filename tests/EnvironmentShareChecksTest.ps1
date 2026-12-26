$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$variableName = 'RemoteScannerTestEnvVar'
$variableValue = 'hello-env'
[Environment]::SetEnvironmentVariable($variableName, $variableValue, 'Process')
try {
    $event = Invoke-BasicEnvironmentVariableExistsCheck -Computer $env:COMPUTERNAME -Name $variableName
    Write-Host "Environment variable exists result: $($event.Result) $($event.Comment)"
    if ($event.Result -ne 'success') { throw 'Environment variable existence check did not succeed' }
    if ($event.Comment -ne $variableValue) { throw 'Environment variable value was not returned' }

    $dispatch = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'environmentvariableexists' `
        -Parameters @{ name = $variableName }
    Write-Host "Environment variable dispatcher result: $($dispatch.Result) $($dispatch.Comment)"
    if ($dispatch.Result -ne 'success') { throw 'Environment variable dispatcher did not succeed' }
} finally {
    [Environment]::SetEnvironmentVariable($variableName, $null, 'Process')
}

$missingVariable = Invoke-BasicEnvironmentVariableExistsCheck -Computer $env:COMPUTERNAME `
    -Name 'RemoteScannerNoSuchVariable123'
Write-Host "Missing environment variable result: $($missingVariable.Result) $($missingVariable.Comment)"
if ($missingVariable.Result -ne 'failure') { throw 'Missing environment variable did not fail' }

$share = Get-CimInstance Win32_Share -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -ne 'IPC$' } | Select-Object -First 1
if (-not $share) { throw 'No existing share is available for the test' }
$shareEvent = Invoke-BasicShareExistsCheck -Computer $env:COMPUTERNAME -ShareName $share.Name
Write-Host "Share exists result for $($share.Name): $($shareEvent.Result) $($shareEvent.Comment)"
if ($shareEvent.Result -ne 'success') { throw 'Existing share check did not succeed' }

$shareDispatch = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'shareexists' `
    -Parameters @{ name = $share.Name }
Write-Host "Share dispatcher result: $($shareDispatch.Result) $($shareDispatch.Comment)"
if ($shareDispatch.Result -ne 'success') { throw 'Share dispatcher did not succeed' }

$missingShare = Invoke-BasicShareExistsCheck -Computer $env:COMPUTERNAME `
    -ShareName 'RemoteScannerNoSuchShare123'
Write-Host "Missing share result: $($missingShare.Result) $($missingShare.Comment)"
if ($missingShare.Result -ne 'failure') { throw 'Missing share did not fail' }
Write-Host 'Environment variable and share checks: success'
