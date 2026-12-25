$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$cases = @(
    @{ Type = 'servicestate'; Service = 'winmgmt'; State = $null; StartMode = $null },
    @{ Type = 'servicestate'; Service = 'winmgmt'; State = 'stopped'; StartMode = $null },
    @{ Type = 'servicestartmode'; Service = 'winmgmt'; State = $null; StartMode = 'automatic' },
    @{ Type = 'servicestartmodeerror'; Service = 'winmgmt'; State = $null; StartMode = 'automatic' },
    @{ Type = 'servicestate'; Service = 'remote-scanner-no-such-service-123'; State = $null; StartMode = $null }
)
foreach ($case in $cases) {
    $parameters = @{ service = $case.Service }
    if ($case.State) { $parameters['state'] = $case.State }
    if ($case.StartMode) { $parameters['startmode'] = $case.StartMode }
    $result = Invoke-RemoteScannerCheck -Computer POI-PC -Type $case.Type -Parameters $parameters
    $variables = if ($result.ContainsKey('Variables') -and $result['Variables']) { $result['Variables'] | ConvertTo-Json -Compress } else { '' }
    Write-Host "$($case.Type) $($case.Service): $($result['Result']) | $($result['Comment']) | $variables"
}
