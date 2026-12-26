$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$computer = $env:COMPUTERNAME
$reboot = Invoke-RemoteScannerCheck -Computer $computer -Type 'reboot' -Parameters @{ force = 'false'; dryrun = 'true' }
Write-Host "Reboot dry-run result: $($reboot.Result) $($reboot.Comment); flags=$($reboot.Variables.flags)"
if ($reboot.Result -ne 'success' -or $reboot.Variables.flags -ne '2' -or $reboot.Variables.dryrun -ne 'true') { throw 'Normal reboot dry run did not use flags=2' }
$forcedReboot = Invoke-RemoteScannerCheck -Computer $computer -Type 'reboot' -Parameters @{ force = 'true'; dryrun = 'true' }
Write-Host "Forced reboot dry-run result: $($forcedReboot.Result) $($forcedReboot.Comment); flags=$($forcedReboot.Variables.flags)"
if ($forcedReboot.Result -ne 'success' -or $forcedReboot.Variables.flags -ne '6') { throw 'Forced reboot dry run did not use flags=6' }
$shutdown = Invoke-RemoteScannerCheck -Computer $computer -Type 'shutdown' -Parameters @{ force = 'false'; dryrun = 'true' }
Write-Host "Shutdown dry-run result: $($shutdown.Result) $($shutdown.Comment); flags=$($shutdown.Variables.flags)"
if ($shutdown.Result -ne 'success' -or $shutdown.Variables.flags -ne '1') { throw 'Normal shutdown dry run did not use flags=1' }
$forcedShutdown = Invoke-RemoteScannerCheck -Computer $computer -Type 'shutdown' -Parameters @{ force = 'true'; dryrun = 'true' }
Write-Host "Forced shutdown dry-run result: $($forcedShutdown.Result) $($forcedShutdown.Comment); flags=$($forcedShutdown.Variables.flags)"
if ($forcedShutdown.Result -ne 'success' -or $forcedShutdown.Variables.flags -ne '5') { throw 'Forced shutdown dry run did not use flags=5' }

$sleepZero = Invoke-RemoteScannerCheck -Computer $computer -Type 'sleep' -Parameters @{ time = '0' }
Write-Host "Zero-second sleep result: $($sleepZero.Result) $($sleepZero.Comment)"
if ($sleepZero.Result -ne 'success' -or $sleepZero.Comment -ne 'Slept for 0 seconds.') { throw 'Zero-second sleep did not succeed' }
$watch = [System.Diagnostics.Stopwatch]::StartNew()
$sleepOne = Invoke-RemoteScannerCheck -Computer $computer -Type 'sleep' -Parameters @{ time = '1' }
$watch.Stop()
Write-Host "One-second sleep result: $($sleepOne.Result) $($sleepOne.Comment); elapsed=$($watch.ElapsedMilliseconds) ms"
if ($sleepOne.Result -ne 'success' -or $watch.ElapsedMilliseconds -lt 900) { throw 'One-second sleep did not really wait' }
$invalidSleep = Invoke-RemoteScannerCheck -Computer $computer -Type 'sleep' -Parameters @{ time = '-1' }
Write-Host "Invalid sleep result: $($invalidSleep.Result) $($invalidSleep.Comment)"
if ($invalidSleep.Result -ne 'failure') { throw 'Negative sleep time did not fail' }

$quit = Invoke-RemoteScannerCheck -Computer $computer -Type 'quit'
Write-Host "Quit result: $($quit.Result) $($quit.Comment); status=$($quit.Variables.status); stop=$($quit.Variables.stoprequested)"
if ($quit.Result -ne 'success' -or $quit.Comment -ne 'All Done' -or $quit.Variables.status -ne 'Finished' -or $quit.Variables.stoprequested -ne 'true') { throw 'Quit did not return the final success event' }
Write-Host 'Reboot, shutdown, sleep, and quit actions: success'
