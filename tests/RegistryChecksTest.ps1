$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$cases = @(
    @{ Label = 'Report ProductName'; Key = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion'; Value = 'ProductName'; Expected = $null },
    @{ Label = 'Wrong expected value'; Key = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion'; Value = 'ProductName'; Expected = 'Definitely Not Windows' },
    @{ Label = 'Missing value'; Key = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion'; Value = 'ThisValueDoesNotExist123'; Expected = $null },
    @{ Label = 'Default HKLM path'; Key = 'SOFTWARE\Microsoft\Windows NT\CurrentVersion'; Value = 'ProductName'; Expected = $null }
)
foreach ($case in $cases) {
    $parameters = @{ key = $case.Key; value = $case.Value; keytype = 'REG_SZ' }
    if ($case.Expected) { $parameters['expected'] = $case.Expected }
    $result = Invoke-RemoteScannerCheck -Computer POI-PC -Type registrykeyvalue -Parameters $parameters
    $variables = if ($result.ContainsKey('Variables')) { $result['Variables'] | ConvertTo-Json -Compress } else { '' }
    Write-Host "$($case.Label): $($result['Result']) | $($result['Comment']) | $variables"
}
