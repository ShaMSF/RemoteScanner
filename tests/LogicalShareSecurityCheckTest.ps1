$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
    $setting = Get-WmiObject -Class Win32_LogicalShareSecuritySetting -ErrorAction Stop | Select-Object -First 1
    if (-not $setting) { throw 'No share fixture was returned' }
    $result = $setting.GetSecurityDescriptor()
    $descriptor = $result.Descriptor
    $aces = @($descriptor.DACL)
    $ace = $aces | Where-Object { $null -ne $_.AccessMask -and -not [string]::IsNullOrWhiteSpace([string]$_.Trustee.Name) } | Select-Object -First 1
    if (-not $ace) { throw 'No share ACE fixture was returned' }
    $domain = [string]$ace.Trustee.Domain
    $user = [string]$ace.Trustee.Name
    $mask = [string]$ace.AccessMask
    $shareName = [string]$setting.Name
    $success = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'logicalsharesecurity' -Parameters @{
        sharename = $shareName; domain = $domain; username = $user; mask = $mask
    }
    Write-Host "Matching share ACE: $($success.Result) $($success.Comment)"
    if ($success.Result -ne 'success') { throw 'Matching share ACE did not succeed' }

    $failure = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'logicalsharesecurity' -Parameters @{
        sharename = $shareName; domain = ''; username = 'NoSuchUser-PortTest'; mask = '0'
    }
    Write-Host "Missing share ACE: $($failure.Result) $($failure.Comment)"
    if ($failure.Result -ne 'failure') { throw 'Missing share ACE did not fail' }
Write-Host 'Logical share security port: success'
