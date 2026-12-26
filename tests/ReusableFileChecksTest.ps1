$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$root = Join-Path $env:TEMP "ReusableFileChecks_$([guid]::NewGuid().ToString('N'))"
$file = Join-Path $root 'sample.bin'
$folder = Join-Path $root 'FolderWithFile'
$null = New-Item -ItemType Directory -Path $folder -Force
$bytes = [byte[]]::new(2 * 1024 * 1024)
$stream = [System.IO.File]::OpenWrite($file)
$stream.Write($bytes, 0, $bytes.Length)
$stream.Close()
Copy-Item -LiteralPath $file -Destination (Join-Path $folder 'sample.bin')
try {
    $size = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'filesize' -Parameters @{ name = $file }
    Write-Host "File size report result: $($size.Result) $($size.Comment)"
    if ($size.Result -ne 'success' -or $size.Comment -notmatch '^\d+$' -or [int]$size.Comment -le 0) { throw 'File size report did not return KB' }
    $wrongSize = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'filesize' -Parameters @{ name = $file; size = '1' }
    Write-Host "Wrong file size result: $($wrongSize.Result) $($wrongSize.Comment)"
    if ($wrongSize.Result -ne 'failure') { throw 'Wrong expected file size did not fail' }
    $rightSize = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'filesize' -Parameters @{ name = $file; size = $size.Comment }
    Write-Host "Correct file size result: $($rightSize.Result) $($rightSize.Comment)"
    if ($rightSize.Result -ne 'success') { throw 'Correct expected file size did not succeed' }

    $folderSize = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'foldersize' -Parameters @{ name = $folder }
    Write-Host "Folder size report result: $($folderSize.Result) $($folderSize.Comment)"
    if ($folderSize.Result -ne 'success' -or $folderSize.Comment -notmatch '^\d+$') { throw 'Folder size report did not return MB' }
    $missingSize = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'filesize' -Parameters @{ name = (Join-Path $root 'missing.bin') }
    Write-Host "Missing file size result: $($missingSize.Result) $($missingSize.Comment)"
    if ($missingSize.Result -ne 'failure') { throw 'Missing file size did not fail' }

    $dateReport = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'filedatecreated' -Parameters @{ name = $file }
    Write-Host "File creation date report result: $($dateReport.Result) $($dateReport.Comment)"
    if ($dateReport.Result -ne 'success') { throw 'File creation date report did not succeed' }
    $actualDate = [string]$dateReport.Comment
    $dateMatch = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'filedatecreated' -Parameters @{ name = $file; datecreated = $actualDate }
    Write-Host "Matching file date result: $($dateMatch.Result) $($dateMatch.Comment)"
    if ($dateMatch.Result -ne 'success') { throw 'Matching file creation date did not succeed' }
    $dateWrong = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'filedatecreated' -Parameters @{ name = $file; datecreated = '2000-01-01' }
    Write-Host "Wrong file date result: $($dateWrong.Result) $($dateWrong.Comment)"
    if ($dateWrong.Result -ne 'failure') { throw 'Wrong file creation date did not fail' }
    $dateMissing = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'filedatecreated' -Parameters @{ name = (Join-Path $root 'missing.bin') }
    Write-Host "Missing file date result: $($dateMissing.Result) $($dateMissing.Comment)"
    if ($dateMissing.Result -ne 'failure') { throw 'Missing file date did not fail' }

    $modifiedReport = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'filedatemodified' -Parameters @{ name = $file }
    Write-Host "File modified date report result: $($modifiedReport.Result) $($modifiedReport.Comment)"
    if ($modifiedReport.Result -ne 'success') { throw 'File modified date report did not succeed' }
    Write-Host 'Reusable file size and date checks: success'
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
}
