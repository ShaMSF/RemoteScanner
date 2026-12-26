$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$root = Join-Path $env:TEMP "RemoteScannerFileOps_$([guid]::NewGuid().ToString('N'))"
$sourceFolder = Join-Path $root 'SourceFolder'
$destFolder = Join-Path $root 'DestFolder'
$sourceFile = Join-Path $sourceFolder 'source.txt'
$destFile = Join-Path $destFolder 'copied.txt'
$null = New-Item -ItemType Directory -Path $sourceFolder, $destFolder -Force
Set-Content -LiteralPath $sourceFile -Value 'hello-file'
try {
    $copy = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'copyfile' `
        -Parameters @{ name = $sourceFile; destination = $destFile }
    Write-Host "Copy file result: $($copy.Result) $($copy.Comment)"
    if ($copy.Result -ne 'success') { throw 'Copy file did not succeed' }
    if (-not (Test-Path -LiteralPath $destFile -PathType Leaf)) { throw 'Copied file was not created' }
    if ((Get-Content -LiteralPath $destFile -Raw).Trim() -ne 'hello-file') { throw 'Copied file content is wrong' }

    $missingCopy = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'copyfile' `
        -Parameters @{ name = (Join-Path $sourceFolder 'missing.txt'); destination = $destFile }
    Write-Host "Missing copy file result: $($missingCopy.Result) $($missingCopy.Comment)"
    if ($missingCopy.Result -ne 'failure') { throw 'Missing copy source did not fail' }

    $nestedFile = Join-Path $sourceFolder 'nested.txt'
    Set-Content -LiteralPath $nestedFile -Value 'hello-folder'
    $copyFolder = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'copyfolder' `
        -Parameters @{ source = $sourceFolder; destination = $destFolder }
    Write-Host "Copy folder result: $($copyFolder.Result) $($copyFolder.Comment)"
    if ($copyFolder.Result -ne 'success') { throw 'Copy folder did not succeed' }
    $copiedNested = Join-Path $destFolder 'SourceFolder\nested.txt'
    if (-not (Test-Path -LiteralPath $copiedNested -PathType Leaf)) {
        $copiedNested = Join-Path $destFolder 'nested.txt'
    }
    if (-not (Test-Path -LiteralPath $copiedNested -PathType Leaf)) { throw 'Copied folder content was not found' }
    Write-Host "Copied folder content verified: $copiedNested"

    $deleteFile = Join-Path $root 'delete.txt'
    Set-Content -LiteralPath $deleteFile -Value 'delete-me'
    $deletedFile = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'deletefile' `
        -Parameters @{ filename = $deleteFile }
    Write-Host "Delete file result: $($deletedFile.Result) $($deletedFile.Comment)"
    if ($deletedFile.Result -ne 'success' -or (Test-Path -LiteralPath $deleteFile)) { throw 'Delete file did not succeed' }
    $missingDelete = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'deletefile' `
        -Parameters @{ filename = $deleteFile }
    Write-Host "Missing delete file result: $($missingDelete.Result) $($missingDelete.Comment)"
    if ($missingDelete.Result -ne 'failure') { throw 'Missing delete file did not fail' }

    $deleteFolder = Join-Path $root 'DeleteFolder'
    $null = New-Item -ItemType Directory -Path $deleteFolder -Force
    Set-Content -LiteralPath (Join-Path $deleteFolder 'child.txt') -Value 'child'
    $deletedFolder = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'deletefolder' `
        -Parameters @{ foldername = $deleteFolder }
    Write-Host "Delete folder result: $($deletedFolder.Result) $($deletedFolder.Comment)"
    if ($deletedFolder.Result -ne 'success' -or (Test-Path -LiteralPath $deleteFolder)) { throw 'Delete folder did not succeed' }
    $missingFolder = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'deletefolder' `
        -Parameters @{ foldername = $deleteFolder }
    Write-Host "Missing delete folder result: $($missingFolder.Result) $($missingFolder.Comment)"
    if ($missingFolder.Result -ne 'failure') { throw 'Missing delete folder did not fail' }

    $newFolder = Join-Path $root 'NewFolder'
    $createdFolder = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'createfolder' `
        -Parameters @{ foldername = $newFolder }
    Write-Host "Create folder result: $($createdFolder.Result) $($createdFolder.Comment)"
    if ($createdFolder.Result -ne 'success' -or -not (Test-Path -LiteralPath $newFolder -PathType Container)) { throw 'Create folder did not succeed' }
    $existingFolder = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'createfolder' `
        -Parameters @{ foldername = $newFolder }
    Write-Host "Existing create folder result: $($existingFolder.Result) $($existingFolder.Comment)"
    if ($existingFolder.Result -ne 'success') { throw 'Existing folder was not reported as success' }
    Write-Host 'File and folder operations: success'
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
}
