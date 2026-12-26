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
