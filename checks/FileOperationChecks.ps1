function Invoke-BasicFileOperationCheck {
    param(
        [string]$Computer,
        [string]$Operation,
        [string]$Source,
        [string]$Destination
    )
    $operation = $Operation.ToLowerInvariant()
    $verification = $operation
    if ($Source) { $Source = $Source -ireplace '%COMPUTERNAME%', $Computer }
    if ($Destination) { $Destination = $Destination -ireplace '%COMPUTERNAME%', $Computer }
    if ([string]::IsNullOrWhiteSpace($Source) -and $operation -ne 'createfolder') {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Source -Comment 'Missing source or target path'
    }

    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($Operation, $Source, $Destination)
        try {
            switch ($Operation) {
                'copyfile' {
                    if (-not (Test-Path -LiteralPath $Source -PathType Leaf -ErrorAction SilentlyContinue)) { return 'NOTFOUND' }
                    if (Test-Path -LiteralPath $Destination -PathType Container -ErrorAction SilentlyContinue) {
                        $destinationPath = Join-Path $Destination (Split-Path -Leaf $Source)
                    } elseif ($Destination.EndsWith('\') -or $Destination.EndsWith('/')) {
                        return 'DESTNOTFOUND'
                    } else {
                        $parent = Split-Path -Parent $Destination -ErrorAction SilentlyContinue
                        if (-not $parent -or -not (Test-Path -LiteralPath $parent -PathType Container -ErrorAction SilentlyContinue)) { return 'DESTNOTFOUND' }
                        $destinationPath = $Destination
                    }
                    Copy-Item -LiteralPath $Source -Destination $destinationPath -Force -ErrorAction Stop
                    return 'SUCCESS'
                }
                'copyfolder' {
                    if (-not (Test-Path -LiteralPath $Source -PathType Container -ErrorAction SilentlyContinue)) { return 'NOTFOUND' }
                    if (-not (Test-Path -LiteralPath $Destination -PathType Container -ErrorAction SilentlyContinue)) { return 'DESTNOTFOUND' }
                    $target = Join-Path $Destination (Split-Path -Leaf $Source)
                    Copy-Item -LiteralPath $Source -Destination $target -Recurse -Force -ErrorAction Stop
                    return 'SUCCESS'
                }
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
            'copyfile' { $Destination }
            'copyfolder' { $Destination }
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
        $comment = if ($operation -in @('copyfolder', 'deletefolder', 'createfolder')) { 'Folder does not exist' } else { 'File does not exist' }
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Source -Comment $comment
    }
    if ($nativeResult -eq 'DESTNOTFOUND') {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Source -Comment "Cannot access folder $Destination"
    }
    if ($nativeResult -like 'ERROR:*') {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Source -Comment $nativeResult
    }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Source -Comment "File operation could not be completed: $nativeResult"
}
