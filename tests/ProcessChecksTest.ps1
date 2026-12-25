$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$cases = @(
    @{ Type = 'processrunning'; Process = 'winlogon.exe' },
    @{ Type = 'processrunning'; Process = 'remote-scanner-no-such-process-123.exe' },
    @{ Type = 'processrunningerror'; Process = 'winlogon.exe' },
    @{ Type = 'processrunningerror'; Process = 'remote-scanner-no-such-process-123.exe' }
)
foreach ($case in $cases) {
    $result = Invoke-RemoteScannerCheck -Computer POI-PC -Type $case.Type `
        -Parameters @{ process = $case.Process }
    Write-Host "$($case.Type) $($case.Process): $($result['Result']) | $($result['Comment'])"
}
