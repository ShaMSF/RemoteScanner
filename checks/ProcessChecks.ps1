function Invoke-BasicProcessCheck {
    param(
        [string]$Computer,
        [string]$ProcessName,
        [switch]$Invert
    )
    $verification = if ($Invert) { 'processrunningerror' } else { 'processrunning' }
    if ([string]::IsNullOrWhiteSpace($ProcessName)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name $ProcessName -Comment 'Missing process name parameter'
    }

    $processName = $ProcessName.Trim()
    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($Name)
        $name = $Name -replace '\.exe$', ''
        $process = Get-Process -Name $name -ErrorAction SilentlyContinue
        if ($process) { return 1 }
        return 0
    } -ArgumentList @($processName)

    if ($null -ne $nativeResult) {
        $running = ([int]$nativeResult -eq 1)
    } else {
        $running = $false
        $names = @($processName)
        if ($processName -notmatch '\.[a-z0-9]+$') { $names += "$processName.exe" }
        foreach ($name in $names) {
            $escapedName = $name.Replace("'", "\'")
            $filter = "Name='$escapedName'"
            $processor = { param($items) return (@($items).Count -gt 0) }
            $result = Invoke-RemoteQuery -Computer $Computer -ClassName Win32_Process `
                -Filter $filter -Processor $processor
            if ($result) { $running = $true; break }
        }
    }

    if ($Invert) {
        if ($running) {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification `
                -Name $processName -Comment 'Process is running'
        }
        return New-BasicCheckEvent -Result 'success' -Verification $verification `
            -Name $processName -Comment 'Process is not running'
    }
    if ($running) {
        return New-BasicCheckEvent -Result 'success' -Verification $verification `
            -Name $processName -Comment 'Process is running'
    }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification `
        -Name $processName -Comment 'Process is not running or could not be queried'
}
