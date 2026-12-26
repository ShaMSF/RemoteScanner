$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\checks\BasicChecks.ps1')
$projectRoot = 'C:\Tools\dev\RemoteScanner'
$testId = [guid]::NewGuid().ToString('N')
$testFolder = Join-Path $projectRoot "scripts\FileContentCommandXmlTest_$testId"
$null = New-Item -ItemType Directory -Path $testFolder -Force
$sampleFile = Join-Path $testFolder 'sample.txt'
$lines = @('first line', 'Error running the previous command: bad', 'Needle-Value here', 'last line NEEDLE')
Set-Content -LiteralPath $sampleFile -Value ($lines -join "`r`n")
$relativeFile = ".\scripts\FileContentCommandXmlTest_$testId\sample.txt"
$xmlPath = Join-Path $testFolder 'query.xml'
$xmlContent = '<scanner><groups><group name="g"><check name="Ping" type="ping" /></group></groups></scanner>'
Set-Content -LiteralPath $xmlPath -Value $xmlContent
try {
    $found = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'filecontainsstring' -Parameters @{
        filename = $relativeFile; searchstring = 'needle-value'; sourcebase = $projectRoot
    }
    Write-Host "Whole-file match result: $($found.Result) $($found.Comment)"
    if ($found.Result -ne 'success') { throw 'Case-insensitive whole-file match did not succeed' }
    $missing = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'filecontainsstring' -Parameters @{
        filename = $relativeFile; searchstring = 'not-present-anywhere'; sourcebase = $projectRoot
    }
    Write-Host "Whole-file missing result: $($missing.Result) $($missing.Comment)"
    if ($missing.Result -ne 'failure') { throw 'Missing whole-file text did not fail' }

    $errorMatch = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'filecontainserrorstring' -Parameters @{
        filename = $relativeFile; searchstring = 'needle-value'; sourcebase = $projectRoot
    }
    Write-Host "Error-string match result: $($errorMatch.Result) $($errorMatch.Comment)"
    if ($errorMatch.Result -ne 'failure') { throw 'Error-string match did not fail as expected' }
    $errorNoMatch = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'filecontainserrorstring' -Parameters @{
        filename = $relativeFile; searchstring = 'not-present-anywhere'; sourcebase = $projectRoot
    }
    Write-Host "Error-string no-match result: $($errorNoMatch.Result) $($errorNoMatch.Comment)"
    if ($errorNoMatch.Result -ne 'success') { throw 'Error-string no-match did not succeed' }

    $readFound = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'filereadline' -Parameters @{
        filename = $relativeFile; searchstring = 'Needle-Value'; sourcebase = $projectRoot
    }
    Write-Host "Case-sensitive line result: $($readFound.Result) $($readFound.Comment)"
    if ($readFound.Result -ne 'success') { throw 'Exact-case line read did not succeed' }
    $readMissing = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'filereadline' -Parameters @{
        filename = $relativeFile; searchstring = 'needle-value'; sourcebase = $projectRoot
    }
    Write-Host "Wrong-case line result: $($readMissing.Result) $($readMissing.Comment)"
    if ($readMissing.Result -ne 'failure') { throw 'Wrong-case line read did not fail' }

    $lastNormal = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'filecontainsstringinlastlines' -Parameters @{
        filename = $relativeFile; searchstring = 'NEEDLE'; lastlines = '2'; sourcebase = $projectRoot
    }
    Write-Host "Last-lines normal result: $($lastNormal.Result) $($lastNormal.Comment)"
    if ($lastNormal.Result -ne 'success') { throw 'Last-lines normal match did not succeed' }
    $lastError = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'filecontainsstringinlastlineserror' -Parameters @{
        filename = $relativeFile; searchstring = 'NEEDLE'; lastlines = '2'; sourcebase = $projectRoot
    }
    Write-Host "Last-lines error result: $($lastError.Result) $($lastError.Comment)"
    if ($lastError.Result -ne 'failure') { throw 'Last-lines error variant did not fail on a match' }
    $lastNormalMissing = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'filecontainsstringinlastlines' -Parameters @{
        filename = $relativeFile; searchstring = 'not-present'; lastlines = '2'; sourcebase = $projectRoot
    }
    Write-Host "Last-lines normal missing result: $($lastNormalMissing.Result) $($lastNormalMissing.Comment)"
    if ($lastNormalMissing.Result -ne 'failure') { throw 'Last-lines normal missing text did not fail' }
    $lastErrorMissing = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'filecontainsstringinlastlineserror' -Parameters @{
        filename = $relativeFile; searchstring = 'not-present'; lastlines = '2'; sourcebase = $projectRoot
    }
    Write-Host "Last-lines error missing result: $($lastErrorMissing.Result) $($lastErrorMissing.Comment)"
    if ($lastErrorMissing.Result -ne 'success') { throw 'Last-lines error missing text did not succeed' }

    $runOk = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'run' -Parameters @{ cmd = 'echo run-ok'; wait = 'true' }
    Write-Host "Run success result: $($runOk.Result) $($runOk.Comment)"
    if ($runOk.Result -ne 'success') { throw 'Successful run command did not succeed' }
    $runFail = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'run' -Parameters @{ cmd = 'exit 3'; wait = 'true' }
    Write-Host "Run failure result: $($runFail.Result) $($runFail.Comment)"
    if ($runFail.Result -ne 'failure' -or $runFail.Comment -notmatch 'Return code=3') { throw 'Run command exit code was not reported' }
    $runAsync = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'run' -Parameters @{ cmd = 'echo async-ok'; wait = 'false' }
    Write-Host "Async run result: $($runAsync.Result) $($runAsync.Comment)"
    if ($runAsync.Result -ne 'success') { throw 'Async run did not start' }

    $stdoutFound = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'readstdout' -Parameters @{
        name = 'echo ReadStdOut-Ok'; searchstring = 'readstdout-ok'; msgsuccess = 'found-ok'; msgfailure = 'not-found'
    }
    Write-Host "ReadStdOut match result: $($stdoutFound.Result) $($stdoutFound.Comment)"
    if ($stdoutFound.Result -ne 'success' -or $stdoutFound.Comment -ne 'found-ok') { throw 'ReadStdOut match did not succeed' }
    $stdoutMissing = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'readstdout' -Parameters @{
        name = 'echo ReadStdOut-Ok'; searchstring = 'missing-text'; msgsuccess = 'found-ok'; msgfailure = 'not-found'
    }
    Write-Host "ReadStdOut missing result: $($stdoutMissing.Result) $($stdoutMissing.Comment)"
    if ($stdoutMissing.Result -ne 'failure' -or $stdoutMissing.Comment -ne 'not-found') { throw 'ReadStdOut missing text did not fail' }

    $xmlTrue = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'xml_querynode' -Parameters @{
        path = $xmlPath; query = '/scanner/groups/group/check[@type="ping"]'; trueaction = 'ping'; falseaction = 'wmi'
    }
    Write-Host "XML true branch result: $($xmlTrue.Result) $($xmlTrue.Comment)"
    if ($xmlTrue.Result -ne 'success' -or $xmlTrue.Comment -notmatch 'RecordCount > 0' -or $xmlTrue.Variables.action -ne 'ping') { throw 'XML true branch was not selected' }
    $xmlFalse = Invoke-RemoteScannerCheck -Computer $env:COMPUTERNAME -Type 'xml_querynode' -Parameters @{
        xml = $xmlContent; query = '/scanner/groups/group/check[@type="missing"]'; trueaction = 'ping'; falseaction = 'wmi'
    }
    Write-Host "XML false branch result: $($xmlFalse.Result) $($xmlFalse.Comment)"
    if ($xmlFalse.Result -ne 'success' -or $xmlFalse.Comment -notmatch 'RecordCount = 0' -or $xmlFalse.Variables.action -ne 'wmi') { throw 'XML false branch was not selected' }
    Write-Host 'File content, command, and XML checks: success'
} finally {
    Remove-Item -LiteralPath $testFolder -Recurse -Force -ErrorAction SilentlyContinue
}
