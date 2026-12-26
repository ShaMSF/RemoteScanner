$script:RemoteScannerProjectRoot = $null
$dir = $PSScriptRoot
if (-not $dir) { $dir = (Get-Location).Path }
while ($dir) {
    if (Test-Path -LiteralPath (Join-Path $dir '.git') -PathType Container -ErrorAction SilentlyContinue) {
        $script:RemoteScannerProjectRoot = $dir
        break
    }
    $parent = Split-Path -Parent $dir -ErrorAction SilentlyContinue
    if (-not $parent -or $parent -eq $dir) { break }
    $dir = $parent
}
if (-not $script:RemoteScannerProjectRoot) { $script:RemoteScannerProjectRoot = Split-Path -Parent $PSScriptRoot }

function Test-RemoteScannerUncPath {
    param([string]$Path)
    return ($Path.Length -gt 0 -and ([int][char]$Path[0] -eq 92))
}

function Resolve-RemoteScannerLocalPath {
    param([string]$Path, [string]$Base)
    if ([string]::IsNullOrWhiteSpace($Path)) { return $Path }
    $rooted = $false
    try { $rooted = [System.IO.Path]::IsPathRooted($Path) } catch {}
    if ($rooted) { return $Path }

    $basePath = $Base
    if (-not $basePath) { $basePath = $script:RemoteScannerProjectRoot }
    if (-not $basePath) { return $Path }
    $relative = $Path -replace '/', '\'
    if ($relative.StartsWith('.\\')) { $relative = $relative.Substring(2) }
    $combined = Join-Path $basePath $relative -ErrorAction SilentlyContinue
    if (-not $combined) { return $Path }
    try { return [System.IO.Path]::GetFullPath($combined) } catch { return $combined }
}

function Invoke-RemoteScannerLocalCopyCheck {
    param([string]$Operation, [string]$Source, [string]$Destination, [string]$Computer, [string]$SourceBase)
    $verification = $Operation
    $resolvedSource = Resolve-RemoteScannerLocalPath -Path $Source -Base $SourceBase
    $isUncDestination = Test-RemoteScannerUncPath -Path $Destination
    if (-not (Test-RemoteScannerLocalComputer -Computer $Computer) -and -not $isUncDestination) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Source `
            -Comment 'For a local source, a remote destination must be a UNC path (\\host\share\folder).'
    }

    try {
        if ($Operation -eq 'copyfile') {
            if (-not (Test-Path -LiteralPath $resolvedSource -PathType Leaf -ErrorAction SilentlyContinue)) {
                return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Source -Comment 'File does not exist'
            }
            if (Test-Path -LiteralPath $Destination -PathType Container -ErrorAction SilentlyContinue) {
                $destinationPath = Join-Path $Destination (Split-Path -Leaf $resolvedSource)
            } elseif ($Destination.EndsWith('\') -or $Destination.EndsWith('/')) {
                return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Source -Comment "Cannot access folder $Destination"
            } else {
                $parent = Split-Path -Parent $Destination -ErrorAction SilentlyContinue
                if (-not $parent -or -not (Test-Path -LiteralPath $parent -PathType Container -ErrorAction SilentlyContinue)) {
                    return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Source -Comment "Cannot access folder $Destination"
                }
                $destinationPath = $Destination
            }
            Copy-Item -LiteralPath $resolvedSource -Destination $destinationPath -Force -ErrorAction Stop
            return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $Source -Comment $Destination
        }

        if (-not (Test-Path -LiteralPath $resolvedSource -PathType Container -ErrorAction SilentlyContinue)) {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Source -Comment 'Folder does not exist'
        }
        if (-not (Test-Path -LiteralPath $Destination -PathType Container -ErrorAction SilentlyContinue)) {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Source -Comment "Cannot access folder $Destination"
        }
        $trimChars = [char[]]@([char]92, [char]47)
        $sourceLeaf = Split-Path -Leaf ($resolvedSource.TrimEnd($trimChars))
        $target = Join-Path $Destination $sourceLeaf
        Copy-Item -LiteralPath $resolvedSource -Destination $target -Recurse -Force -ErrorAction Stop
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $Source -Comment $Destination
    } catch {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Source -Comment "ERROR: $($_.Exception.Message)"
    }
}

function Invoke-BasicFileOperationCheck {
    param(
        [string]$Computer,
        [string]$Operation,
        [string]$Source,
        [string]$Destination,
        [string]$SourceBase
    )
    $operation = $Operation.ToLowerInvariant()
    $verification = $operation
    if ($Source) { $Source = $Source -ireplace '%COMPUTERNAME%', $Computer }
    if ($Destination) { $Destination = $Destination -ireplace '%COMPUTERNAME%', $Computer }
    if ([string]::IsNullOrWhiteSpace($Source) -and $operation -ne 'createfolder') {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Source -Comment 'Missing source or target path'
    }

    if ($operation -in @('copyfile', 'copyfolder')) {
        return Invoke-RemoteScannerLocalCopyCheck -Operation $operation -Source $Source `
            -Destination $Destination -Computer $Computer -SourceBase $SourceBase
    }

    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($Operation, $Source, $Destination)
        try {
            switch ($Operation) {
                'deletefile' {
                    if (-not (Test-Path -LiteralPath $Source -PathType Leaf -ErrorAction SilentlyContinue)) { return 'NOTFOUND' }
                    Remove-Item -LiteralPath $Source -Force -ErrorAction Stop
                    return 'SUCCESS'
                }
                'deletefolder' {
                    if (-not (Test-Path -LiteralPath $Source -PathType Container -ErrorAction SilentlyContinue)) { return 'NOTFOUND' }
                    Remove-Item -LiteralPath $Source -Recurse -Force -ErrorAction Stop
                    return 'SUCCESS'
                }
                'createfolder' {
                    if (Test-Path -LiteralPath $Source -PathType Container -ErrorAction SilentlyContinue) { return 'ALREADYEXISTS' }
                    New-Item -ItemType Directory -Path $Source -Force -ErrorAction Stop | Out-Null
                    return 'SUCCESS'
                }
                default { return 'UNKNOWN' }
            }
        } catch { return "ERROR: $($_.Exception.Message)" }
    } -ArgumentList @($operation, $Source, $Destination)

    if ($nativeResult -eq 'SUCCESS') {
        $comment = switch ($operation) {
            'deletefile' { 'File deleted' }
            'deletefolder' { 'Folder deleted' }
            'createfolder' { 'Folder created' }
            default { 'Success' }
        }
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $Source -Comment $comment
    }
    if ($nativeResult -eq 'ALREADYEXISTS' -and $operation -eq 'createfolder') {
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $Source -Comment 'Folder already exists'
    }
    if ($nativeResult -eq 'NOTFOUND') {
        $comment = if ($operation -eq 'deletefolder') { 'Folder does not exist' } else { 'File does not exist' }
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Source -Comment $comment
    }
    if ($nativeResult -like 'ERROR:*') {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Source -Comment $nativeResult
    }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Source -Comment "File operation could not be completed: $nativeResult"
}

function Invoke-BasicAppendTextToLocalFileCheck {
    param([string]$Computer, [string]$FileName, [string]$Text, [string]$SourceBase)
    $verification = 'appendtexttolocalfile'
    if ([string]::IsNullOrWhiteSpace($FileName)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $FileName -Comment 'Missing filename parameter'
    }
    if ([string]::IsNullOrEmpty($Text)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $FileName -Comment 'Missing text parameter'
    }
    if ($FileName) { $FileName = $FileName -ireplace '%COMPUTERNAME%', $Computer }
    $resolvedFile = Resolve-RemoteScannerLocalPath -Path $FileName -Base $SourceBase
    $isUncFile = Test-RemoteScannerUncPath -Path $resolvedFile
    if (-not (Test-RemoteScannerLocalComputer -Computer $Computer) -and -not $isUncFile) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $FileName `
            -Comment 'For a local file, a remote target must be a UNC path (\\host\share\file).'
    }

    try {
        $allText = Get-Content -LiteralPath $resolvedFile -Raw -ErrorAction Stop
    } catch {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedFile `
            -Comment "Problem opening file: $($_.Exception.Message)"
    }
    if ($null -eq $allText) { $allText = '' }
    if ($allText.IndexOf($Text, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) {
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $resolvedFile `
            -Comment 'Text already in file'
    }

    try {
        $prefix = ''
        if ($allText.Length -gt 0 -and -not $allText.EndsWith("`n")) { $prefix = "`r`n" }
        [System.IO.File]::AppendAllText($resolvedFile, $prefix + $Text + "`r`n")
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $resolvedFile `
            -Comment 'Text written to file'
    } catch {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedFile `
            -Comment "Error appending to file: $($_.Exception.Message)"
    }
}

function Invoke-BasicOldFilesCheck {
    param([string]$Computer, [string]$Path, [string]$MaxAge, [string]$SourceBase, [switch]$Delete)
    $verification = if ($Delete) { 'deleteoldfiles' } else { 'oldfiles' }
    if ([string]::IsNullOrWhiteSpace($Path)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Path -Comment 'Missing folder parameter'
    }
    if ([string]::IsNullOrWhiteSpace($MaxAge)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Path -Comment 'Missing maxage parameter'
    }
    try { $ageLimit = [int]$MaxAge } catch {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Path -Comment 'Invalid maxage parameter'
    }
    if ($ageLimit -lt 0) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Path -Comment 'maxage must be zero or greater'
    }
    if ($Path) { $Path = $Path -ireplace '%COMPUTERNAME%', $Computer }
    $resolvedFolder = Resolve-RemoteScannerLocalPath -Path $Path -Base $SourceBase
    $isUncFolder = Test-RemoteScannerUncPath -Path $resolvedFolder
    if (-not (Test-RemoteScannerLocalComputer -Computer $Computer) -and -not $isUncFolder) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Path `
            -Comment 'For a local folder, a remote target must be a UNC path (\\host\share\folder).'
    }
    if (-not (Test-Path -LiteralPath $resolvedFolder -PathType Container -ErrorAction SilentlyContinue)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedFolder `
            -Comment 'Folder does not exist'
    }

    $events = @()
    $files = @(Get-ChildItem -LiteralPath $resolvedFolder -File -Force -ErrorAction SilentlyContinue)
    foreach ($file in $files) {
        try {
            $age = (Get-Date) - $file.LastWriteTime
            $ageDays = [int][Math]::Floor($age.TotalDays)
            $comment = "DateLastModified ($($file.LastWriteTime.ToString('o'))) = $ageDays days old"
            if ($ageDays -gt $ageLimit) {
                if ($Delete) {
                    try {
                        Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop
                        $events += New-BasicCheckEvent -Result 'success' -Verification $verification `
                            -Name $file.FullName -Comment "File Deleted - DateLastModified Age = $ageDays days old"
                    } catch {
                        $events += New-BasicCheckEvent -Result 'failure' -Verification $verification `
                            -Name $file.FullName -Comment "Error deleting file: $($_.Exception.Message)"
                    }
                }
                else {
                    $events += New-BasicCheckEvent -Result 'failure' -Verification $verification `
                        -Name $file.FullName -Comment $comment
                }
            }
            else {
                if ($Delete) { $comment = "File NOT deleted - $comment" }
                $events += New-BasicCheckEvent -Result 'success' -Verification $verification `
                    -Name $file.FullName -Comment $comment
            }
        } catch {
            $events += New-BasicCheckEvent -Result 'failure' -Verification $verification `
                -Name $file.FullName -Comment "Could not read file date: $($_.Exception.Message)"
        }
    }
    if ($events.Count -gt 0) { return $events }
}
