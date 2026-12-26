$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$root = Join-Path $env:TEMP "OldFilesPort_$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $root -Force
$oldFile = Join-Path $root 'old.txt'
$newFile = Join-Path $root 'new.txt'
'old' | Set-Content -LiteralPath $oldFile -Encoding ASCII
'new' | Set-Content -LiteralPath $newFile -Encoding ASCII
(Get-Item -LiteralPath $oldFile).LastWriteTime = (Get-Date).AddDays(-10)
try {
    $events = @(Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'oldfiles' -Parameters @{
        name = $root; maxage = '5'
    })
    Write-Host "Old-files events: $($events.Count)"
    if ($events.Count -ne 2) { throw "Expected old and recent file events, got $($events.Count)" }
    $oldEvent = $events | Where-Object { $_.Name -like '*old.txt*' } | Select-Object -First 1
    $newEvent = $events | Where-Object { $_.Name -like '*new.txt*' } | Select-Object -First 1
    if (-not $oldEvent -or $oldEvent.Result -ne 'failure') { throw 'Old file did not produce a failure event' }
    if (-not $newEvent -or $newEvent.Result -ne 'success') { throw 'Recent file did not produce a success event' }
    if (-not (Test-Path -LiteralPath $oldFile)) { throw 'oldfiles deleted the old file' }

    $missing = @(Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'oldfiles' -Parameters @{
        name = (Join-Path $root 'missing-folder'); maxage = '5'
    })
    Write-Host "Missing folder events: $($missing.Count)"
    if ($missing.Count -ne 1 -or $missing[0].Result -ne 'failure') { throw 'Missing folder did not return one failure' }
    Write-Host 'Old-files port: success'
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
}
