function Invoke-BasicRegistryKeyExistsCheck {
    param([string]$Computer, [string]$KeyPath, [switch]$Invert, [bool]$ErrorIfKeyDoesNotExist)
    $verification = if ($Invert) { 'registrykeyexistserror' } else { 'registrykeyexists' }
    $parsed = Split-RemoteScannerRegistryPath -KeyPath $KeyPath
    if ($null -eq $parsed) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Invalid registry key path'
    }
    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($NativePath)
        try {
            if (Test-Path -LiteralPath $NativePath -PathType Container -ErrorAction SilentlyContinue) { return 'FOUND' }
            return 'NOTFOUND'
        } catch { return $null }
    } -ArgumentList @($parsed.NativePath)

    $exists = $null
    if ($nativeResult -eq 'FOUND') { $exists = $true }
    if ($nativeResult -eq 'NOTFOUND') { $exists = $false }
    if ($null -eq $exists) {
        $provider = Get-RemoteScannerRegistryProvider -Computer $Computer
        if ($provider) {
            try {
                if ([string]::IsNullOrWhiteSpace($parsed.SubKey)) { $exists = $true }
                else {
                    $result = $provider.EnumKey([uint32]$parsed.Hive, $parsed.SubKey)
                    $exists = ([int]$result.ReturnValue -eq 0)
                }
            } catch { $exists = $null }
        }
    }
    if ($null -eq $exists) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Registry key could not be queried'
    }
    if ($Invert) {
        if ($exists) { return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Registry key exists' }
        if ($ErrorIfKeyDoesNotExist) { return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Registry key does not exist' }
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $KeyPath -Comment 'Registry key does not exist'
    }
    if ($exists) { return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $KeyPath -Comment 'Registry key exists' }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Registry key does not exist'
}

function Invoke-BasicRegistryKeySetCheck {
    param([string]$Computer, [string]$KeyPath, [string]$ValueName, [string]$Value, [string]$KeyType = 'REG_SZ')
    $verification = 'registrykeyset'
    $parsed = Split-RemoteScannerRegistryPath -KeyPath $KeyPath
    if ($null -eq $parsed) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Invalid registry key path'
    }
    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($NativePath)
        try {
            if (-not (Test-Path -LiteralPath $NativePath -PathType Container -ErrorAction SilentlyContinue)) {
                New-Item -Path $NativePath -Force -ErrorAction Stop | Out-Null
            }
            return 'SUCCESS'
        } catch { return "ERROR: $($_.Exception.Message)" }
    } -ArgumentList @($parsed.NativePath)

    if ($nativeResult -ne 'SUCCESS') {
        if ($nativeResult -like 'ERROR:*') {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment $nativeResult
        }
        $provider = Get-RemoteScannerRegistryProvider -Computer $Computer
        if (-not $provider) { return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Could not connect to computer' }
        try {
            $result = $provider.CreateKey([uint32]$parsed.Hive, $parsed.SubKey)
            if ([int]$result.ReturnValue -ne 0) {
                return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment "CreateKey returned $($result.ReturnValue)"
            }
        } catch {
            return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment "Registry key creation failed: $($_.Exception.Message)"
        }
    }

    if (-not [string]::IsNullOrWhiteSpace($ValueName)) {
        $valueEvent = Invoke-BasicRegistrySetValueCheck -Computer $Computer -KeyPath $KeyPath `
            -ValueName $ValueName -Value $Value -KeyType $KeyType
        if ($valueEvent.Result -ne 'success') { return $valueEvent }
        return New-BasicCheckEvent -Result 'success' -Verification $verification `
            -Name $KeyPath -Comment "Registry key and value $ValueName created"
    }
    return New-BasicCheckEvent -Result 'success' -Verification $verification `
        -Name $KeyPath -Comment 'Registry key created'
}

function Invoke-BasicRegistryKeyDeleteCheck {
    param([string]$Computer, [string]$KeyPath, [switch]$IncludeSubkeys)
    $verification = 'registrykeydelete'
    $parsed = Split-RemoteScannerRegistryPath -KeyPath $KeyPath
    if ($null -eq $parsed) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Invalid registry key path'
    }
    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($NativePath, $IncludeSubkeys)
        try {
            if (-not (Test-Path -LiteralPath $NativePath -PathType Container -ErrorAction SilentlyContinue)) { return 'NOTFOUND' }
            if ($IncludeSubkeys) { Remove-Item -LiteralPath $NativePath -Recurse -Force -ErrorAction Stop }
            else { Remove-Item -LiteralPath $NativePath -Force -ErrorAction Stop }
            return 'SUCCESS'
        } catch { return "ERROR: $($_.Exception.Message)" }
    } -ArgumentList @($parsed.NativePath, [bool]$IncludeSubkeys)

    if ($nativeResult -eq 'SUCCESS') {
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $KeyPath -Comment 'Key deleted'
    }
    if ($nativeResult -eq 'NOTFOUND') {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Registry key does not exist'
    }
    if ($nativeResult -like 'ERROR:*') {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment $nativeResult
    }
    $provider = Get-RemoteScannerRegistryProvider -Computer $Computer
    if (-not $provider) { return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Could not connect to computer' }
    try {
        $result = $provider.DeleteKey([uint32]$parsed.Hive, $parsed.SubKey)
        if ([int]$result.ReturnValue -eq 0) {
            return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $KeyPath -Comment 'Key deleted'
        }
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment "DeleteKey returned $($result.ReturnValue)"
    } catch {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment "Registry key deletion failed: $($_.Exception.Message)"
    }
}

function Invoke-BasicRegistryValueExistsCheck {
    param([string]$Computer, [string]$KeyPath, [string]$ValueName, [switch]$Invert, [bool]$ErrorIfKeyDoesNotExist)
    $verification = if ($Invert) { 'registrykeyexistserror' } else { 'registrykeyvalueexists' }
    $parsed = Split-RemoteScannerRegistryPath -KeyPath $KeyPath
    if ($null -eq $parsed) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Invalid registry key path'
    }
    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($NativePath, $ValueName)
        try {
            $property = Get-ItemProperty -LiteralPath $NativePath -Name $ValueName -ErrorAction SilentlyContinue
            if ($null -eq $property) { return 'NOTFOUND' }
            return 'FOUND'
        } catch { return $null }
    } -ArgumentList @($parsed.NativePath, $ValueName)

    $exists = $null
    if ($nativeResult -eq 'FOUND') { $exists = $true }
    if ($nativeResult -eq 'NOTFOUND') { $exists = $false }
    if ($null -eq $exists) {
        $provider = Get-RemoteScannerRegistryProvider -Computer $Computer
        if ($provider) {
            try {
                $result = $provider.EnumValues([uint32]$parsed.Hive, $parsed.SubKey)
                if ([int]$result.ReturnValue -eq 0) {
                    $names = @($result.sNames) | Where-Object { $_ -is [string] }
                    $exists = @($names | Where-Object { $_ -ieq $ValueName }).Count -gt 0
                }
            } catch { $exists = $null }
        }
    }
    if ($null -eq $exists) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Registry value could not be queried'
    }
    if ($Invert) {
        if ($exists) { return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Registry value exists' }
        if ($ErrorIfKeyDoesNotExist) { return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Registry value does not exist' }
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $KeyPath -Comment 'Registry value does not exist'
    }
    if ($exists) { return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $KeyPath -Comment 'Registry value exists' }
    return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Registry value does not exist'
}
