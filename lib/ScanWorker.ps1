param(
    [string]$WorkerProjectRoot,
    [string]$WorkerDataFile,
    [string]$WorkerConfigFile,
    [string]$TargetComputer,
    [string]$WorkerCheckType,
    [string]$WorkerParametersJson
)

$workerResult = . (Join-Path $WorkerProjectRoot 'RemoteScanner.ps1') `
    -DataFile $WorkerDataFile -ConfigFile $WorkerConfigFile -NoRun
$workerForms = @($workerResult | Where-Object { $_ -is [System.Windows.Forms.Form] })
foreach ($workerForm in $workerForms) { $workerForm.Close() }

$workerParameters = @{}
if ($WorkerParametersJson) {
    try {
        $jsonObject = $WorkerParametersJson | ConvertFrom-Json
        foreach ($property in $jsonObject.PSObject.Properties) {
            $workerParameters[$property.Name] = [string]$property.Value
        }
    } catch {
        $workerParameters = @{}
    }
}

Invoke-ScanForComputer -Computer $TargetComputer -CheckType $WorkerCheckType `
    -DataFile $WorkerDataFile -Parameters $workerParameters | Out-Null
