$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$fixtureRoot = Join-Path $env:TMPDIR 'RemoteScannerDesktopIconTest'
New-Item -ItemType Directory -Path $fixtureRoot -Force | Out-Null
Set-Content -LiteralPath (Join-Path $fixtureRoot 'icon.txt') -Value 'icon'
try {
    $success = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'desktopiconexists' -Parameters @{
        filename = 'icon.txt'
        desktoppath = $fixtureRoot
    }
    Write-Host "Existing desktop file: $($success.Result) $($success.Comment)"
    if ($success.Result -ne 'success' -or $success.Comment -notmatch 'File exists: icon.txt') { throw 'Existing desktop file did not succeed' }
    if (-not $success.Variables.ContainsKey('field1')) { throw 'Logged-on username field1 was not returned' }
    $failure = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'desktopiconexists' -Parameters @{
        filename = 'missing.txt'
        desktoppath = $fixtureRoot
    }
    Write-Host "Missing desktop file: $($failure.Result) $($failure.Comment)"
    if ($failure.Result -ne 'failure' -or $failure.Comment -notmatch 'File does not exist: missing.txt') { throw 'Missing desktop file did not fail' }
    $noUser = Invoke-RemoteScannerCheck -Computer 'remote-scanner-no-such-host.invalid' -Type 'desktopiconexists' -Parameters @{ filename = 'icon.txt' }
    Write-Host "No user: $($noUser.Result) $($noUser.Comment)"
    if ($noUser.Result -ne 'failure' -or $noUser.Comment -notmatch 'No user logged on') { throw 'No-user case did not fail' }
    Write-Host 'Desktop-icon-exists port: success'
} finally {
    Remove-Item -LiteralPath $fixtureRoot -Recurse -Force -ErrorAction SilentlyContinue
}
