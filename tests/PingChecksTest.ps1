$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
foreach ($computer in @('POI-LT', 'POI-PC')) {
    $result = Invoke-RemoteScannerCheck -Computer $computer -Type ping
    $variables = if ($result.ContainsKey('Variables')) { $result['Variables'] | ConvertTo-Json -Compress } else { '' }
    Write-Host "$computer result=$($result['Result']) name=$($result['Name']) comment=$($result['Comment']) variables=$variables"
}
