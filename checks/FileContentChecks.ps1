function Invoke-BasicFileContentCheck {
    param(
        [string]$Computer,
        [string]$Operation,
        [string]$FileName,
        [string]$SearchString,
        [int]$LastLines = 10,
        [string]$SourceBase
    )
    $verification = $Operation.ToLowerInvariant()
    if ([string]::IsNullOrWhiteSpace($FileName)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $FileName -Comment 'Missing filename parameter'
    }
    if ($null -eq $SearchString) { $SearchString = '' }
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
    $lines = @($allText -split '\r?\n')

    switch ($verification) {
        'filecontainsstring' {
            $found = $allText.IndexOf($SearchString, [System.StringComparison]::OrdinalIgnoreCase) -ge 0
            if ($found) {
                return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $resolvedFile `
                    -Comment "$SearchString in file" -Variables @{ field2 = $SearchString }
            }
            return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedFile `
                -Comment "$SearchString is not in file"
        }
        'filecontainserrorstring' {
            $previousLine = ''
            foreach ($line in $lines) {
                if ($line.IndexOf($SearchString, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) {
                    $comment = $line
                    if ($line -match 'ERROR RUNNING THE PREVIOUS COMMAND' -and $previousLine) { $comment = $previousLine }
                    return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedFile -Comment $comment
                }
                $previousLine = $line
            }
            return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $resolvedFile `
                -Comment "no matches found for string: $SearchString"
        }
        'filereadline' {
            $matchText = $null
            foreach ($line in $lines) {
                if ($line.Contains($SearchString)) { $matchText = $line }
            }
            if ($null -eq $matchText) {
                return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedFile `
                    -Comment "$SearchString is not in file"
            }
            return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $resolvedFile -Comment $matchText
        }
        'filecontainsstringinlastlines' {
            if ($LastLines -le 0) {
                return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedFile `
                    -Comment 'lastlines must be greater than zero'
            }
            $start = [Math]::Max(0, $lines.Count - $LastLines)
            $recentLines = @()
            for ($lineIndex = [int]$start; $lineIndex -lt $lines.Count; $lineIndex++) {
                $recentLines += $lines[$lineIndex]
            }
            $match = $null
            foreach ($line in $recentLines) {
                if ($line.Contains($SearchString)) { $match = $line; break }
            }
            $isErrorVariant = $verification -eq 'filecontainsstringinlastlineserror'
            if ($match) {
                $comment = $match.Substring(0, [Math]::Min(80, $match.Length))
                $fieldLength = if ($isErrorVariant) { 30 } else { 50 }
                $field = $match.Substring(0, [Math]::Min($fieldLength, $match.Length))
                return New-BasicCheckEvent -Result $(if ($isErrorVariant) { 'failure' } else { 'success' }) `
                    -Verification $verification -Name $resolvedFile -Comment $comment -Variables @{ field1 = $field }
            }
            $comment = "$SearchString is not in last $LastLines lines."
            return New-BasicCheckEvent -Result $(if ($isErrorVariant) { 'success' } else { 'failure' }) `
                -Verification $verification -Name $resolvedFile -Comment $comment
        }
        'filecontainsstringinlastlineserror' {
            if ($LastLines -le 0) {
                return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedFile `
                    -Comment 'lastlines must be greater than zero'
            }
            $start = [Math]::Max(0, $lines.Count - $LastLines)
            $recentLines = @()
            for ($lineIndex = [int]$start; $lineIndex -lt $lines.Count; $lineIndex++) {
                $recentLines += $lines[$lineIndex]
            }
            $match = $null
            foreach ($line in $recentLines) {
                if ($line.Contains($SearchString)) { $match = $line; break }
            }
            $isErrorVariant = $verification -eq 'filecontainsstringinlastlineserror'
            if ($match) {
                $comment = $match.Substring(0, [Math]::Min(80, $match.Length))
                $fieldLength = if ($isErrorVariant) { 30 } else { 50 }
                $field = $match.Substring(0, [Math]::Min($fieldLength, $match.Length))
                return New-BasicCheckEvent -Result $(if ($isErrorVariant) { 'failure' } else { 'success' }) `
                    -Verification $verification -Name $resolvedFile -Comment $comment -Variables @{ field1 = $field }
            }
            $comment = "$SearchString is not in last $LastLines lines."
            return New-BasicCheckEvent -Result $(if ($isErrorVariant) { 'success' } else { 'failure' }) `
                -Verification $verification -Name $resolvedFile -Comment $comment
        }
        default {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedFile `
                -Comment "Unknown file content check: $verification"
        }
    }
}

function Invoke-BasicFileShowStringAfterMatchCheck {
    param([string]$Computer, [string]$FileName, [string]$SearchString, [string]$SourceBase)
    $verification = 'fileshowstringaftermatch'
    if ([string]::IsNullOrWhiteSpace($FileName)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $FileName -Comment 'Missing filename parameter'
    }
    if ($null -eq $SearchString) { $SearchString = '' }
    if ($SearchString.Length -eq 0) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $FileName -Comment 'Missing search string parameter'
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
    $lines = @($allText -split '\r?\n')
    $events = @()
    foreach ($line in $lines) {
        if ($null -eq $line) { continue }
        $index = $line.IndexOf($SearchString, [System.StringComparison]::OrdinalIgnoreCase)
        if ($index -lt 0) { continue }
        $location = $line.Substring($index + $SearchString.Length)
        $location = $location.Replace(']LOG]!>', '').Replace("'", '')
        $result = if ($line.Contains('10S01')) { 'success' } else { 'failure' }
        $events += New-BasicCheckEvent -Result $result -Verification $verification `
            -Name $resolvedFile -Comment $location
    }
    if ($events.Count -gt 0) { return $events }
}
