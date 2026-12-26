$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$computer = $env:COMPUTERNAME
$regKey = 'HKCU:\RemoteScannerReusableTests'
$regValue = 'ReusableString'
$multiValue = 'ReusableMulti'
$null = New-Item -Path $regKey -Force -ErrorAction Stop
Set-ItemProperty -Path $regKey -Name $regValue -Value 'actual-value' -Type String -Force
Set-ItemProperty -Path $regKey -Name $multiValue -Value @('first', 'second') -Type MultiString -Force
try {
    $envReport = Invoke-RemoteScannerCheck -Computer $computer -Type 'environmentvariablevalue' -Parameters @{ name = 'COMPUTERNAME' }
    Write-Host "Environment value report result: $($envReport.Result) $($envReport.Comment)"
    if ($envReport.Result -ne 'success') { throw 'Environment value report did not succeed' }
    $actualEnv = [string]$envReport.Comment
    $envMatch = Invoke-RemoteScannerCheck -Computer $computer -Type 'environmentvariablevalue' -Parameters @{ name = 'COMPUTERNAME'; envvalue = $actualEnv }
    Write-Host "Environment value match result: $($envMatch.Result) $($envMatch.Comment)"
    if ($envMatch.Result -ne 'success') { throw 'Matching environment value did not succeed' }
    $envWrong = Invoke-RemoteScannerCheck -Computer $computer -Type 'environmentvariablevalue' -Parameters @{ name = 'COMPUTERNAME'; envvalue = 'definitely-not-the-value' }
    Write-Host "Wrong environment value result: $($envWrong.Result) $($envWrong.Comment)"
    if ($envWrong.Result -ne 'failure') { throw 'Wrong environment value did not fail' }
    $envSubstring = if ($actualEnv.Length -ge 3) { $actualEnv.Substring(0, 3) } else { $actualEnv }
    $envContains = Invoke-RemoteScannerCheck -Computer $computer -Type 'environmentvariablevaluecontains' -Parameters @{ name = 'COMPUTERNAME'; substring = $envSubstring }
    Write-Host "Environment contains result: $($envContains.Result) $($envContains.Comment)"
    if ($envContains.Result -ne 'success') { throw 'Environment substring match did not succeed' }
    $envNotContains = Invoke-RemoteScannerCheck -Computer $computer -Type 'environmentvariablevaluecontains' -Parameters @{ name = 'COMPUTERNAME'; substring = 'not-present-anywhere' }
    Write-Host "Environment not-contains result: $($envNotContains.Result) $($envNotContains.Comment)"
    if ($envNotContains.Result -ne 'failure') { throw 'Missing environment substring did not fail' }

    $fullRegistryPath = "$regKey\$regValue"
    $registryMatch = Invoke-RemoteScannerCheck -Computer $computer -Type 'registrykeyvalueerror' -Parameters @{
        name = $fullRegistryPath; keytype = 'REG_SZ'; keyvalue = 'actual-value'; errorifkeydoesnotexist = 'true'
    }
    Write-Host "Registry matching value result: $($registryMatch.Result) $($registryMatch.Comment)"
    if ($registryMatch.Result -ne 'failure' -or $registryMatch.Comment -ne 'actual-value') { throw 'Matching registry value did not produce the old failure result' }
    $registryDifferent = Invoke-RemoteScannerCheck -Computer $computer -Type 'registrykeyvalueerror' -Parameters @{
        name = $fullRegistryPath; keytype = 'REG_SZ'; keyvalue = 'different-value'; errorifkeydoesnotexist = 'true'
    }
    Write-Host "Registry different value result: $($registryDifferent.Result) $($registryDifferent.Comment)"
    if ($registryDifferent.Result -ne 'success' -or $registryDifferent.Comment -ne 'actual-value') { throw 'Different registry value did not produce the old success result' }
    $registryMissing = Invoke-RemoteScannerCheck -Computer $computer -Type 'registrykeyvalueerror' -Parameters @{
        name = "$regKey\MissingValue"; keytype = 'REG_SZ'; keyvalue = 'x'; errorifkeydoesnotexist = 'true'
    }
    Write-Host "Missing registry value result: $($registryMissing.Result) $($registryMissing.Comment)"
    if ($registryMissing.Result -ne 'failure') { throw 'Missing registry value did not fail when requested' }
    $registryMissingAllowed = Invoke-RemoteScannerCheck -Computer $computer -Type 'registrykeyvalueerror' -Parameters @{
        name = "$regKey\MissingValue"; keytype = 'REG_SZ'; keyvalue = 'x'; errorifkeydoesnotexist = 'false'
    }
    Write-Host "Allowed missing registry value result: $($registryMissingAllowed.Result) $($registryMissingAllowed.Comment)"
    if ($registryMissingAllowed.Result -ne 'success') { throw 'Allowed missing registry value did not succeed' }

    $multiFullPath = "$regKey\$multiValue"
    $multiFound = Invoke-RemoteScannerCheck -Computer $computer -Type 'registrykeymulticontains' -Parameters @{
        name = $multiFullPath; keyvalue = 'second'
    }
    Write-Host "Registry multi-string match result: $($multiFound.Result) $($multiFound.Comment)"
    if ($multiFound.Result -ne 'success' -or $multiFound.Comment -ne 'second') { throw 'Registry multi-string match did not succeed' }
    $multiMissing = Invoke-RemoteScannerCheck -Computer $computer -Type 'registrykeymulticontains' -Parameters @{
        name = $multiFullPath; keyvalue = 'third'
    }
    Write-Host "Registry multi-string missing result: $($multiMissing.Result) $($multiMissing.Comment)"
    if ($multiMissing.Result -ne 'failure') { throw 'Registry multi-string missing value did not fail' }

    $task = Get-ScheduledTask -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $task) { throw 'No scheduled task is available for the real task test' }
    $taskExists = Invoke-RemoteScannerCheck -Computer $computer -Type 'scheduledtaskexists' -Parameters @{ name = $task.TaskName }
    Write-Host "Existing scheduled task result: $($taskExists.Result) $($taskExists.Comment)"
    if ($taskExists.Result -ne 'success') { throw 'Existing scheduled task was not found' }
    $taskMissing = Invoke-RemoteScannerCheck -Computer $computer -Type 'scheduledtaskexists' -Parameters @{ name = "RemoteScannerMissing_$([guid]::NewGuid().ToString('N'))" }
    Write-Host "Missing scheduled task result: $($taskMissing.Result) $($taskMissing.Comment)"
    if ($taskMissing.Result -ne 'failure') { throw 'Missing scheduled task did not fail' }

    $eventCount = Invoke-RemoteScannerCheck -Computer $computer -Type 'eventlogerrorcount' -Parameters @{ logfile = 'Application'; hours = '24' }
    Write-Host "Event log error count result: $($eventCount.Result) $($eventCount.Comment)"
    if ($eventCount.Comment -match '^\d+$') {
        $count = [int]$eventCount.Comment
        if ($count -gt 0 -and $eventCount.Result -ne 'failure') { throw 'Positive event count did not fail' }
        if ($count -eq 0 -and $eventCount.Result -ne 'success') { throw 'Zero event count did not succeed' }
    } elseif ($eventCount.Comment -ne 'Log not found or could not be queried') {
        throw 'Event log count was not numeric'
    }
    $invalidLog = Invoke-RemoteScannerCheck -Computer $computer -Type 'eventlogerrorcount' -Parameters @{ logfile = 'RemoteScannerNoSuchLog'; hours = '24' }
    Write-Host "Invalid event log result: $($invalidLog.Result) $($invalidLog.Comment)"
    if ($invalidLog.Result -ne 'failure') { throw 'Invalid event log did not fail' }

    $freeDisk = Invoke-RemoteScannerCheck -Computer $computer -Type 'freediskspace' -Parameters @{ driveletter = 'C:'; minimumsize = '0' }
    Write-Host "Free disk space result: $($freeDisk.Result) $($freeDisk.Comment)"
    if ($freeDisk.Result -ne 'success' -or $freeDisk.Comment -notmatch 'Free space: \d+ MB') { throw 'Free disk space check did not report free MB' }
    $driveSize = Invoke-RemoteScannerCheck -Computer $computer -Type 'drivesize' -Parameters @{ driveletter = 'C:' }
    Write-Host "Drive size result: $($driveSize.Result) $($driveSize.Comment)"
    if ($driveSize.Result -ne 'success' -or $driveSize.Comment -notmatch 'Drive size: \d+ MB') { throw 'Drive size check did not report size MB' }
    $missingDisk = Invoke-RemoteScannerCheck -Computer $computer -Type 'freediskspace' -Parameters @{ driveletter = 'ZZ:'; minimumsize = '0' }
    Write-Host "Missing disk result: $($missingDisk.Result) $($missingDisk.Comment)"
    if ($missingDisk.Result -ne 'failure' -or $missingDisk.Comment -ne 'Drive not found') { throw 'Missing disk did not report Drive not found' }

    $logicalDevices = Invoke-RemoteScannerCheck -Computer $computer -Type 'logicaldeviceerror'
    Write-Host "Logical device check result: $($logicalDevices.Result) $($logicalDevices.Comment)"
    if ($logicalDevices.Result -notin @('success', 'failure') -or [string]::IsNullOrWhiteSpace($logicalDevices.Comment)) { throw 'Logical device check did not return a result' }
    Write-Host 'Reusable environment, registry, task, event log, and disk checks: success'
} finally {
    Remove-Item -Path $regKey -Recurse -Force -ErrorAction SilentlyContinue
}
