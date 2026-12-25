$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
foreach ($computer in @('POI-LT', 'POI-PC')) {
    $result = $null
    $elapsed = Measure-Command { $result = Invoke-BasicPingCheck -Computer $computer -Fast }
    Write-Host "$computer fast elapsed seconds: $($elapsed.TotalSeconds)"
    if ($result -is [hashtable]) {
        Write-Host "$computer fast result=$($result['Result']) name=$($result['Name']) comment=$($result['Comment'])"
    } else {
        Write-Host "$computer fast returned no event"
    }
}
