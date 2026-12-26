$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$root = Join-Path $env:TEMP "AppendTextToLocalFile_$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $root -Force
$file = Join-Path $root 'hosts.txt'
'' | Set-Content -LiteralPath $file -Encoding ASCII
try {
    $first = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'appendtexttolocalfile' -Parameters @{
        filename = $file; text = '10.0.0.1 example-host'
    }
    Write-Host "First append: $($first.Result) $($first.Comment)"
    if ($first.Result -ne 'success') { throw 'First append did not succeed' }
    $content = Get-Content -LiteralPath $file -Raw
    if ($content -notmatch '10\.0\.0\.1 example-host') { throw 'Appended text was not written' }

    $beforeSecond = Get-Content -LiteralPath $file -Raw
    $second = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'appendtexttolocalfile' -Parameters @{
        filename = $file; text = '10.0.0.1 example-host'
    }
    Write-Host "Duplicate append: $($second.Result) $($second.Comment)"
    if ($second.Result -ne 'success' -or $second.Comment -notmatch 'already') { throw 'Duplicate append was not detected' }
    $afterSecond = Get-Content -LiteralPath $file -Raw
    if ($afterSecond -cne $beforeSecond) { throw 'Duplicate append changed the file content' }
    $occurrences = [regex]::Matches($afterSecond, [regex]::Escape('10.0.0.1 example-host'), 'IgnoreCase').Count
    if ($occurrences -ne 1) { throw "Duplicate append occurrence count was $occurrences" }

    $missing = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'appendtexttolocalfile' -Parameters @{
        filename = (Join-Path $root 'missing.txt'); text = 'missing-file-text'
    }
    Write-Host "Missing file: $($missing.Result) $($missing.Comment)"
    if ($missing.Result -ne 'failure') { throw 'Missing file did not fail' }
    Write-Host 'Append text port: success'
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
}
