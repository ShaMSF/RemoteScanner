$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$path = 'C:\Windows\System32\notepad.exe'
$info = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($path)
$actual = [string]$info.FileVersion
if ([string]::IsNullOrWhiteSpace($actual)) { $actual = [string]$info.ProductVersion }
$match = Invoke-BasicFileVersionCheck -Computer $env:COMPUTERNAME -Path $path -ExpectedVersion $actual
$mismatch = Invoke-BasicFileVersionCheck -Computer $env:COMPUTERNAME -Path $path -ExpectedVersion '0.0.0.0'
Write-Host "Actual version: $actual"
Write-Host "Matching version result: $($match.Result) $($match.Comment)"
Write-Host "Mismatched version result: $($mismatch.Result) $($mismatch.Comment)"
if ($match.Result -ne 'success') { throw 'Matching file version did not succeed' }
if ($mismatch.Result -ne 'failure') { throw 'Mismatched file version did not fail' }
