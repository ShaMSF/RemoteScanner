$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$adapter = Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled=True' -ErrorAction Stop |
    Where-Object { $_.IPAddress -and $_.IPSubnet } | Select-Object -First 1
if (-not $adapter) { throw 'No IP-enabled adapter fixture was found' }
$ips = @($adapter.IPAddress)
$masks = @($adapter.IPSubnet)
$address = $null
$mask = $null
for ($i = 0; $i -lt $ips.Count; $i++) {
    $candidate = [string]$ips[$i]
    if ($candidate -match '^\d{1,3}(\.\d{1,3}){3}$' -and $i -lt $masks.Count) {
        $address = $candidate
        $mask = [string]$masks[$i]
        break
    }
}
if (-not $address -or -not $mask) { throw 'No IPv4 address/subnet fixture was found' }
$success = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'ipsubnet' -Parameters @{ ipaddress = $address }
Write-Host "Local subnet calculation: $($success.Result) $($success.Comment)"
if ($success.Result -ne 'success' -or $success.Comment -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { throw 'Local subnet calculation did not succeed' }
$failure = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'ipsubnet' -Parameters @{ ipaddress = '192.0.2.1' }
Write-Host "Unmatched address: $($failure.Result) $($failure.Comment)"
if ($failure.Result -ne 'failure') { throw 'Unmatched address did not fail' }
Write-Host 'IP-subnet port: success'
