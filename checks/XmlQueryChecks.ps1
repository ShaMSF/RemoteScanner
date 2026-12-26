function Invoke-BasicXmlQueryCheck {
    param(
        [string]$Computer,
        [string]$Query,
        [string]$TrueAction,
        [string]$FalseAction,
        [string]$Xml,
        [string]$Path,
        [string]$SourceBase
    )
    $verification = 'xml_querynode'
    if ([string]::IsNullOrWhiteSpace($Query)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Query -Comment 'Missing XML query'
    }
    $document = New-Object System.Xml.XmlDocument
    try {
        if (-not [string]::IsNullOrWhiteSpace($Xml)) {
            $document.LoadXml($Xml)
        } else {
            $xmlPath = $Path
            if (-not $xmlPath) { $xmlPath = Join-Path $script:RemoteScannerProjectRoot 'config\basic.xml' }
            $xmlPath = Resolve-RemoteScannerLocalPath -Path $xmlPath -Base $SourceBase
            $document.Load($xmlPath)
        }
        $nodes = @($document.SelectNodes($Query))
        $count = $nodes.Count
    } catch {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $Query `
            -Comment "XML query failed: $($_.Exception.Message)"
    }

    if ($count -gt 0) {
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $Query `
            -Comment "RecordCount > 0, Processing TrueAction: $TrueAction" `
            -Variables @{ recordcount = [string]$count; action = $TrueAction }
    }
    # The VBS logs success for both branches; the selected action differs.
    return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $Query `
        -Comment "RecordCount = 0, Processing FalseAction: $FalseAction" `
        -Variables @{ recordcount = '0'; action = $FalseAction }
}
