function Split-RemoteScannerRegistryPath {
    param([string]$KeyPath)
    $hives = @{
        'HKLM' = @{ Id = [uint32]2147483650; Drive = 'HKLM:' }
        'HKEY_LOCAL_MACHINE' = @{ Id = [uint32]2147483650; Drive = 'HKLM:' }
        'HKCU' = @{ Id = [uint32]2147483651; Drive = 'HKCU:' }
        'HKEY_CURRENT_USER' = @{ Id = [uint32]2147483651; Drive = 'HKCU:' }
        'HKU' = @{ Id = [uint32]2147483649; Drive = 'HKU:' }
        'HKEY_USERS' = @{ Id = [uint32]2147483649; Drive = 'HKU:' }
        'HKCR' = @{ Id = [uint32]2147483648; Drive = 'HKCR:' }
        'HKEY_CLASSES_ROOT' = @{ Id = [uint32]2147483648; Drive = 'HKCR:' }
        'HKCC' = @{ Id = [uint32]2147483652; Drive = 'HKCC:' }
        'HKEY_CURRENT_CONFIG' = @{ Id = [uint32]2147483652; Drive = 'HKCC:' }
    }
    $normalized = $KeyPath.Trim()
    $separator = $normalized.IndexOf('\')
    if ($separator -gt 0) {
        $hiveName = $normalized.Substring(0, $separator).ToUpperInvariant()
        if ($hives.ContainsKey($hiveName)) {
            $subKey = $normalized.Substring($separator + 1)
            return @{
                Hive = $hives[$hiveName].Id
                SubKey = $subKey
                NativePath = $hives[$hiveName].Drive + '\' + $subKey
            }
        }
    }
    return @{
        Hive = [uint32]2147483650
        SubKey = $KeyPath
        NativePath = 'HKLM:\' + $KeyPath
    }
}

function Invoke-BasicRegistryValueCheck {
    param(
        [string]$Computer,
        [string]$KeyPath,
        [string]$ValueName,
        [string]$Expected,
        [string]$KeyType = 'REG_SZ'
    )
    if ([string]::IsNullOrWhiteSpace($KeyPath)) {
        return New-BasicCheckEvent -Result 'failure' -Verification 'registrykeyvalue' `
            -Name $KeyPath -Comment 'Missing registry key parameter'
    }

    if ($null -eq $ValueName) { $ValueName = '' }
    $parsed = Split-RemoteScannerRegistryPath -KeyPath $KeyPath
    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($NativePath, $ValueName)
        try {
            $key = Get-Item -LiteralPath $NativePath -ErrorAction Stop
            $value = $key.GetValue($ValueName)
            if ($null -eq $value) { return 'NOTFOUND' }
            return [string]$value
        } catch {
            return 'NOTFOUND'
        }
    } -ArgumentList @($parsed.NativePath, $ValueName)

    $actual = $null
    if ($nativeResult -and $nativeResult -ne 'NOTFOUND') {
        $actual = [string]$nativeResult
    }

    if ($null -eq $actual) {
        $methodName = switch ($KeyType.ToUpperInvariant()) {
            'REG_DWORD' { 'GetDWORDValue' }
            'REG_BINARY' { 'GetBinaryValue' }
            'REG_QWORD' { 'GetQWORDValue' }
            'REG_EXPAND_SZ' { 'GetExpandedStringValue' }
            'REG_MULTI_SZ' { 'GetMultiStringValue' }
            default { 'GetStringValue' }
        }
        $session = $null
        try {
            $option = New-CimSessionOption -Protocol DCOM -ErrorAction Stop
            $session = New-CimSession -ComputerName $Computer -SessionOption $option -ErrorAction Stop
            $result = Invoke-CimMethod -CimSession $session -Namespace 'root\default' `
                -ClassName StdRegProv -MethodName $methodName -Arguments @{
                    hDefKey = [uint32]$parsed.Hive
                    sSubKeyName = $parsed.SubKey
                    sValueName = $ValueName
                } -ErrorAction Stop
            if ([int]$result.ReturnValue -eq 0) {
                if ($methodName -in @('GetStringValue', 'GetExpandedStringValue')) {
                    $actual = [string]$result.sValue
                } else {
                    $actual = [string]$result.uValue
                }
            }
        } catch {
            $actual = $null
        } finally {
            if ($session) { $null = Remove-CimSession -CimSession $session -ErrorAction SilentlyContinue }
        }
    }

    $eventName = if ([string]::IsNullOrWhiteSpace($ValueName)) { $KeyPath } else { "$KeyPath\$ValueName" }
    if ($null -eq $actual -or [string]::IsNullOrWhiteSpace($actual)) {
        return New-BasicCheckEvent -Result 'failure' -Verification 'registrykeyvalue' `
            -Name $eventName -Comment 'Registry value is blank or could not be read'
    }
    if ($Expected -and $actual -ne $Expected) {
        return New-BasicCheckEvent -Result 'failure' -Verification 'registrykeyvalue' `
            -Name $eventName -Comment "Expecting: $Expected Actual: $actual"
    }
    return New-BasicCheckEvent -Result 'success' -Verification 'registrykeyvalue' `
        -Name $eventName -Comment "Value: $actual" -Variables @{ registryvalue = $actual }
}
