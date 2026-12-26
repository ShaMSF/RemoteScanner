$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$root = Join-Path $env:TEMP "FileShowStringAfterMatch_$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $root -Force
$file = Join-Path $root 'sample.log'
$noMatchFile = Join-Path $root 'no-match.log'
'prefix NEEDLE 10S01 location-text' | Set-Content -LiteralPath $file -Encoding ASCII
'prefix NEEDLE no-marker' | Set-Content -LiteralPath $noMatchFile -Encoding ASCII
try {
    $events = @(Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'fileshowstringaftermatch' -Parameters @{
        filename = $file; searchstring = 'NEEDLE'
    })
    Write-Host "Matching-line events: $($events.Count)"
    $successEvent = $events | Where-Object { $_.Comment -like '*location-text*' } | Select-Object -First 1
    if (-not $successEvent -or $successEvent.Result -ne 'success') { throw '10S01 match did not return success with post-match text' }

    $failureEvents = @(Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'fileshowstringaftermatch' -Parameters @{
        filename = $noMatchFile; searchstring = 'NEEDLE'
    })
    Write-Host "Non-10S01 match events: $($failureEvents.Count)"
    if ($failureEvents.Count -ne 1 -or $failureEvents[0].Result -ne 'failure') { throw 'Non-10S01 match did not return one failure' }

    $noMatch = @(Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'fileshowstringaftermatch' -Parameters @{
        filename = $noMatchFile; searchstring = 'not-present'
    })
    Write-Host "No-match events: $($noMatch.Count)"
    if ($noMatch.Count -ne 0) { throw 'No-match should preserve the legacy no-event behavior' }

    $missing = @(Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'fileshowstringaftermatch' -Parameters @{
        filename = (Join-Path $root 'missing.log'); searchstring = 'NEEDLE'
    })
    Write-Host "Missing-file events: $($missing.Count)"
    if ($missing.Count -ne 1 -or $missing[0].Result -ne 'failure') { throw 'Missing file did not return one failure' }
    Write-Host 'File-show-after-match port: success'
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
}
