function Invoke-BasicLogicalFileSecurityCheck {
    param(
        [string]$Computer,
        [string]$FileName,
        [string]$Domain,
        [string]$UserName,
        [string]$Mask,
        [string]$SourceBase
    )
    $verification = 'logicalfilesecurity'
    if ([string]::IsNullOrWhiteSpace($FileName)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $FileName -Comment 'Missing filename parameter'
    }
    if ([string]::IsNullOrWhiteSpace($UserName)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $FileName -Comment 'Missing username parameter'
    }
    if ([string]::IsNullOrWhiteSpace($Mask)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $FileName -Comment 'Missing mask parameter'
    }
    if ($FileName) { $FileName = $FileName -ireplace '%COMPUTERNAME%', $Computer }
    if (Test-RemoteScannerLocalComputer -Computer $Computer) {
        $resolvedFile = Resolve-RemoteScannerLocalPath -Path $FileName -Base $SourceBase
    }
    else {
        $resolvedFile = $FileName
    }
    $displayName = if ([string]::IsNullOrEmpty($Domain)) { $UserName } else { '{0}\{1}' -f $Domain, $UserName }
    $escapedPath = $resolvedFile.Replace('\', '\\').Replace("'", "''")
    $parameters = @{
        Class = 'Win32_LogicalFileSecuritySetting'
        Filter = "Path='$escapedPath'"
        ErrorAction = 'Stop'
    }
    if (-not (Test-RemoteScannerLocalComputer -Computer $Computer)) { $parameters.ComputerName = $Computer }
    try { $setting = Get-WmiObject @parameters } catch {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedFile `
            -Comment "Problem reading file security: $($_.Exception.Message)"
    }
    if (-not $setting) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedFile `
            -Comment 'File security settings could not be read'
    }
    try { $result = $setting.GetSecurityDescriptor() } catch {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedFile `
            -Comment "Problem reading security descriptor: $($_.Exception.Message)"
    }
    $descriptor = $result.Descriptor
    if (-not $descriptor) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedFile `
            -Comment 'Security descriptor could not be read'
    }
    $dacl = $descriptor.DACL
    if ($null -eq $dacl) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedFile `
            -Comment 'No DACL found'
    }

    foreach ($ace in @($dacl)) {
        $trustee = $ace.Trustee
        $aceName = [string]$trustee.Name
        $aceDomain = [string]$trustee.Domain
        $nameMatches = ($aceName -ieq $UserName)
        $domainMatches = if ([string]::IsNullOrEmpty($Domain)) { $nameMatches } else { $nameMatches -and ($aceDomain -ieq $Domain) }
        if (-not $domainMatches) { continue }
        $actualMask = [string]$ace.AccessMask
        $matches = ($actualMask -eq [string]$Mask)
        if (-not $matches) {
            try { $matches = ([uint32]$actualMask -eq [uint32]$Mask) } catch { $matches = $false }
        }
        $result = if ($matches) { 'success' } else { 'failure' }
        $comment = if ($matches) { "$displayName, Mask: $actualMask" } else { "Expecting mask: $Mask, Actual mask: $actualMask" }
        return New-BasicCheckEvent -Result $result -Verification $verification -Name $resolvedFile -Comment $comment
    }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $resolvedFile `
        -Comment "$displayName has no ACE in DACL"
}

function Invoke-BasicLogicalShareSecurityCheck {
    param([string]$Computer, [string]$ShareName, [string]$Domain, [string]$UserName, [string]$Mask)
    $verification = 'logicalsharesecurity'
    if ([string]::IsNullOrWhiteSpace($ShareName)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $ShareName -Comment 'Missing share name parameter'
    }
    if ([string]::IsNullOrWhiteSpace($UserName)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $ShareName -Comment 'Missing username parameter'
    }
    if ([string]::IsNullOrWhiteSpace($Mask)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $ShareName -Comment 'Missing mask parameter'
    }
    $displayName = if ([string]::IsNullOrEmpty($Domain)) { $UserName } else { '{0}\{1}' -f $Domain, $UserName }
    $escapedShare = $ShareName.Replace("'", "''")
    $parameters = @{
        Class = 'Win32_LogicalShareSecuritySetting'
        Filter = "Name='$escapedShare'"
        ErrorAction = 'Stop'
    }
    if (-not (Test-RemoteScannerLocalComputer -Computer $Computer)) { $parameters.ComputerName = $Computer }
    try { $setting = Get-WmiObject @parameters } catch {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $ShareName `
            -Comment "Problem reading share security: $($_.Exception.Message)"
    }
    if (-not $setting) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $ShareName `
            -Comment 'Share security settings could not be read'
    }
    try { $result = $setting.GetSecurityDescriptor() } catch {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $ShareName `
            -Comment "Problem reading security descriptor: $($_.Exception.Message)"
    }
    $descriptor = $result.Descriptor
    if (-not $descriptor) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $ShareName `
            -Comment 'Security descriptor could not be read'
    }
    $dacl = $descriptor.DACL
    if ($null -eq $dacl) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $ShareName `
            -Comment 'No DACL found'
    }

    foreach ($ace in @($dacl)) {
        $trustee = $ace.Trustee
        $aceName = [string]$trustee.Name
        $aceDomain = [string]$trustee.Domain
        $nameMatches = ($aceName -ieq $UserName)
        $domainTextMatches = ($aceDomain -ieq $Domain)
        if ([string]::IsNullOrEmpty($Domain) -and [string]::IsNullOrEmpty($aceDomain)) { $domainTextMatches = $true }
        $domainMatches = $nameMatches -and $domainTextMatches
        if (-not $domainMatches) { continue }
        $actualMask = [string]$ace.AccessMask
        $matches = ($actualMask -eq [string]$Mask)
        if (-not $matches) {
            try { $matches = ([uint32]$actualMask -eq [uint32]$Mask) } catch { $matches = $false }
        }
        $result = if ($matches) { 'success' } else { 'failure' }
        $comment = if ($matches) { "$displayName, Mask: $actualMask" } else { "Expecting mask: $Mask, Actual mask: $actualMask" }
        return New-BasicCheckEvent -Result $result -Verification $verification -Name $ShareName -Comment $comment
    }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $ShareName `
        -Comment "$displayName has no ACE in DACL"
}
