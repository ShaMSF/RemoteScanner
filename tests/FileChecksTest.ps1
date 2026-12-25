$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$cases = @(
    @{ Type = 'fileexists'; Path = 'C:\Windows\System32\drivers\etc\hosts' },
    @{ Type = 'fileexists'; Path = 'C:\Windows\System32\drivers\etc\not-a-real-file.txt' },
    @{ Type = 'folderexists'; Path = 'C:\Windows' },
    @{ Type = 'folderexists'; Path = 'C:\Windows\NoSuchFolder123' }
)
foreach ($case in $cases) {
    $result = Invoke-RemoteScannerCheck -Computer POI-PC -Type $case.Type `
        -Parameters @{ path = $case.Path }
    Write-Host "$($case.Type) $($case.Path): $($result.Result) | $($result.Comment)"
}
