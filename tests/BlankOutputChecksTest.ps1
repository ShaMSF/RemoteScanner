$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$result = Invoke-RemoteScannerCheck -Computer POI-LT -Type loggedonuser
Write-Host "Offline logged-on-user: $($result['Result']) | $($result['Comment'])"

function Invoke-RemoteQuery {
    param($Computer, [string]$ClassName, $Processor)
    return @{}
}
$result = Invoke-BasicComputerInfoCheck -Computer POI-PC
Write-Host "Blank computer info: $($result['Result']) | $($result['Comment'])"

function Invoke-RemoteQuery {
    param($Computer, [string]$ClassName, [string]$Filter, [scriptblock]$Processor)
    $fake = [pscustomobject]@{ DeviceID = 'C:'; FreeSpace = $null; Size = $null }
    return & $Processor @($fake)
}
$result = Invoke-BasicDiskCheck -Computer POI-PC
Write-Host "Blank disk values: $($result['Result']) | $($result['Comment'])"
