$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$projectRoot = 'C:\Tools\dev\RemoteScanner'
$testId = [guid]::NewGuid().ToString('N')
$projectSourceRoot = Join-Path $projectRoot "scripts\RemoteScannerLocalCopyTest_$testId"
$sourceFolder = Join-Path $projectSourceRoot 'SourceFolder'
$sourceFile = Join-Path $projectSourceRoot 'source.txt'
$destRootLocal = Join-Path $env:TEMP "RemoteScannerLocalCopyTest_$testId"
$destFileFolder = Join-Path $destRootLocal 'DestFile'
$destFolder = Join-Path $destRootLocal 'DestFolder'
$tempRelative = $env:TEMP -replace '^[A-Za-z]:\\', ''
$destRootUnc = "\\127.0.0.1\C$\$tempRelative\RemoteScannerLocalCopyTest_$testId"
$destFileUnc = "$destRootUnc\DestFile\copied.txt"
$destFolderUnc = "$destRootUnc\DestFolder"
$null = New-Item -ItemType Directory -Path $sourceFolder, $destFileFolder, $destFolder -Force
Set-Content -LiteralPath $sourceFile -Value 'hello-local-project'
Set-Content -LiteralPath (Join-Path $sourceFolder 'nested.txt') -Value 'hello-local-folder'
$relativeSource = ".\scripts\RemoteScannerLocalCopyTest_$testId\source.txt"
$relativeSourceFolder = ".\scripts\RemoteScannerLocalCopyTest_$testId\SourceFolder"
try {
    Write-Host "UNC detection: $(Test-RemoteScannerUncPath -Path $destFileUnc)"
    $resolved = Resolve-RemoteScannerLocalPath -Path $relativeSource
    Write-Host "Automatic project-root resolution: $resolved"
    if ($resolved -ne $sourceFile) { throw 'Automatic project-root resolution did not find the project source' }

    $copy = Invoke-RemoteScannerCheck -Computer '127.0.0.1' -Type 'copyfile' -Parameters @{
        name = $relativeSource
        sourcebase = $projectRoot
        destination = $destFileUnc
    }
    Write-Host "Local project copy file result: $($copy.Result) $($copy.Comment)"
    if ($copy.Result -ne 'success') { throw 'Local project copy file did not succeed' }
    $copiedFile = Join-Path $destFileFolder 'copied.txt'
    if (-not (Test-Path -LiteralPath $copiedFile -PathType Leaf)) { throw 'Copied file was not found on the destination share' }
    if ((Get-Content -LiteralPath $copiedFile -Raw).Trim() -ne 'hello-local-project') { throw 'Copied file content is wrong' }
    Write-Host 'Local project file copied to UNC destination: True'

    $folderDestinationUnc = "$destRootUnc\DestFile"
    $folderCopy = Invoke-RemoteScannerCheck -Computer '127.0.0.1' -Type 'copyfile' -Parameters @{
        name = $relativeSource
        sourcebase = $projectRoot
        destination = $folderDestinationUnc
    }
    Write-Host "Local project copy into UNC folder result: $($folderCopy.Result) $($folderCopy.Comment)"
    if ($folderCopy.Result -ne 'success') { throw 'Local project copy into UNC folder did not succeed' }
    $copiedIntoFolder = Join-Path $destFileFolder 'source.txt'
    if (-not (Test-Path -LiteralPath $copiedIntoFolder -PathType Leaf)) { throw 'File was not copied into the UNC destination folder' }
    if ((Get-Content -LiteralPath $copiedIntoFolder -Raw).Trim() -ne 'hello-local-project') { throw 'Folder-destination copy content is wrong' }
    Write-Host 'Local project file copied into UNC folder: True'

    $missing = Invoke-RemoteScannerCheck -Computer '127.0.0.1' -Type 'copyfile' -Parameters @{
        name = ".\scripts\RemoteScannerLocalCopyTest_$testId\missing.txt"
        sourcebase = $projectRoot
        destination = $destFileUnc
    }
    Write-Host "Missing local source result: $($missing.Result) $($missing.Comment)"
    if ($missing.Result -ne 'failure') { throw 'Missing local source did not fail' }

    $nativeDestination = Invoke-RemoteScannerCheck -Computer '127.0.0.1' -Type 'copyfile' -Parameters @{
        name = $relativeSource
        sourcebase = $projectRoot
        destination = 'C:\Temp\copied.txt'
    }
    Write-Host "Remote native destination result: $($nativeDestination.Result) $($nativeDestination.Comment)"
    if ($nativeDestination.Result -ne 'failure' -or $nativeDestination.Comment -notmatch 'UNC path') { throw 'Remote native destination was not rejected clearly' }

    $copyFolder = Invoke-RemoteScannerCheck -Computer '127.0.0.1' -Type 'copyfolder' -Parameters @{
        source = $relativeSourceFolder
        sourcebase = $projectRoot
        destination = $destFolderUnc
    }
    Write-Host "Local project copy folder result: $($copyFolder.Result) $($copyFolder.Comment)"
    if ($copyFolder.Result -ne 'success') { throw 'Local project copy folder did not succeed' }
    $copiedNested = Join-Path $destFolder 'SourceFolder\nested.txt'
    if (-not (Test-Path -LiteralPath $copiedNested -PathType Leaf)) { throw 'Copied folder content was not found on the destination share' }
    if ((Get-Content -LiteralPath $copiedNested -Raw).Trim() -ne 'hello-local-folder') { throw 'Copied folder content is wrong' }
    Write-Host 'Local project folder copied to UNC destination: True'
    Write-Host 'Local project source to UNC destination: success'
} finally {
    Remove-Item -LiteralPath $projectSourceRoot -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $destRootLocal -Recurse -Force -ErrorAction SilentlyContinue
}
