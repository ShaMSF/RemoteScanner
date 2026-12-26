$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$root = 'HKCU:\RemoteScannerTests\FailedSystemApplications'
$entry = "$root\Package1\Strange1"
Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
try {
    New-Item -Path $entry -Force | Out-Null
    New-ItemProperty -Path $entry -Name '_State' -Value 'Failure' -PropertyType String -Force | Out-Null
    $failureEvents = @(Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'failedsystemapplications' -Parameters @{ registrypath = $root })
    Write-Host "Failure fixture events: $($failureEvents.Count)"
    $summary = @($failureEvents | Where-Object { $_.Result -eq 'failure' -and $_.Comment -eq '1' })
    if ($summary.Count -eq 0) { throw 'Failure fixture did not return the failed-program summary' }
    Set-ItemProperty -Path $entry -Name '_State' -Value 'Success'
    $successEvents = @(Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'failedsystemapplications' -Parameters @{ registrypath = $root })
    Write-Host "Success fixture events: $($successEvents.Count)"
    $summary = @($successEvents | Where-Object { $_.Result -eq 'success' -and $_.Comment -eq '0' })
    if ($summary.Count -eq 0) { throw 'Non-failure fixture did not return the zero-failure summary' }
    Write-Host 'Failed-system-applications port: success'
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
}
