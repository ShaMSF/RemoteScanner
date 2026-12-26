$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$fixture = Get-WinEvent -LogName System -MaxEvents 1 -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $fixture) { throw 'No System event fixture was found' }
$successEvents = @(Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'win32_ntlogevent' -Parameters @{
    eventcode = [string]$fixture.Id
    daysago = '36500'
})
Write-Host "Matching event results: $($successEvents.Count)"
$successes = @($successEvents | Where-Object { $_.Result -eq 'success' })
if ($successes.Count -eq 0) { throw 'No successful System event results were returned' }
$successes | Select-Object -First 2 | ForEach-Object {
    $event = $_
    Write-Host "Event: $($event.Name) $($event.Comment)"
    if ($event.Comment -notmatch '\d') { throw 'Event timestamp was not returned' }
}
if ($successes.Count -ge 2) {
    if (-not $successes[0].Variables.ContainsKey('field1')) { throw 'First event did not return field1' }
    if (-not $successes[1].Variables.ContainsKey('field2')) { throw 'Second event did not return field2' }
}
$noMatch = @(Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'win32_ntlogevent' -Parameters @{
    eventcode = '0'
    daysago = '1'
})
if ($noMatch.Count -ne 0) { throw 'No-match event code should not emit an event' }
Write-Host 'Win32-NT-log-event port: success'
