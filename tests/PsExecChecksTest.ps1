$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$cases = @(
    @{ Command = 'hostname'; Arguments = $null },
    @{ Command = 'remote-scanner-no-such-command-123'; Arguments = $null }
)
foreach ($case in $cases) {
    $result = Invoke-RemoteScannerCheck -Computer POI-PC -Type psexec `
        -Parameters @{ command = $case.Command; timeout = 10 }
    $exitCode = if ($result.ContainsKey('Variables') -and $result['Variables'].ContainsKey('psexecexitcode')) {
        $result['Variables']['psexecexitcode']
    } else { '' }
    Write-Host "$($case.Command): $($result['Result']) | $($result['Comment']) | exit=$exitCode"
}
