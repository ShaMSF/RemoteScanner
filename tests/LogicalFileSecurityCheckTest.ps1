$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$root = Join-Path $env:TEMP "LogicalFileSecurityPort_$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $root -Force
$file = Join-Path $root 'acl.txt'
'acl fixture' | Set-Content -LiteralPath $file -Encoding ASCII
try {
    $escaped = $file.Replace('\', '\\').Replace("'", "''")
    $setting = Get-WmiObject -Class Win32_LogicalFileSecuritySetting -Filter "Path='$escaped'" -ErrorAction Stop
    $result = $setting.GetSecurityDescriptor()
    $descriptor = $result.Descriptor
    $aces = @($descriptor.DACL)
    $ace = $aces | Where-Object { $null -ne $_.AccessMask -and -not [string]::IsNullOrWhiteSpace([string]$_.Trustee.Name) } | Select-Object -First 1
    if (-not $ace) { throw 'No ACE fixture was returned' }
    $domain = [string]$ace.Trustee.Domain
    $user = [string]$ace.Trustee.Name
    $mask = [string]$ace.AccessMask
    $success = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'logicalfilesecurity' -Parameters @{
        filename = $file; domain = $domain; username = $user; mask = $mask
    }
    Write-Host "Matching ACE: $($success.Result) $($success.Comment)"
    if ($success.Result -ne 'success') { throw 'Matching ACE did not succeed' }

    $failure = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'logicalfilesecurity' -Parameters @{
        filename = $file; domain = ''; username = 'NoSuchUser-PortTest'; mask = '0'
    }
    Write-Host "Missing ACE: $($failure.Result) $($failure.Comment)"
    if ($failure.Result -ne 'failure') { throw 'Missing ACE did not fail' }
    Write-Host 'Logical file security port: success'
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
}
