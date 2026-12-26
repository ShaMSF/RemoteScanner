function Split-RemoteScannerRegistryPath {
    param([string]$KeyPath)
    $hives = @{
        'HKLM' = @{ Id = [uint32]2147483650; Drive = 'HKLM:' }
        'HKEY_LOCAL_MACHINE' = @{ Id = [uint32]2147483650; Drive = 'HKLM:' }
        'HKCU' = @{ Id = [uint32]2147483649; Drive = 'HKCU:' }
        'HKEY_CURRENT_USER' = @{ Id = [uint32]2147483649; Drive = 'HKCU:' }
        'HKU' = @{ Id = [uint32]2147483651; Drive = 'HKU:' }
        'HKEY_USERS' = @{ Id = [uint32]2147483651; Drive = 'HKU:' }
        'HKCR' = @{ Id = [uint32]2147483648; Drive = 'HKCR:' }
        'HKEY_CLASSES_ROOT' = @{ Id = [uint32]2147483648; Drive = 'HKCR:' }
        'HKCC' = @{ Id = [uint32]2147483653; Drive = 'HKCC:' }
        'HKEY_CURRENT_CONFIG' = @{ Id = [uint32]2147483653; Drive = 'HKCC:' }
    }
    $normalized = $KeyPath.Trim()
    $separator = $normalized.IndexOf('\')
    if ($separator -gt 0) {
        $hiveName = $normalized.Substring(0, $separator).ToUpperInvariant().TrimEnd(':')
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

function Get-RemoteScannerRegistryProvider {
    param([string]$Computer)
    try {
        if (Test-RemoteScannerLocalComputer -Computer $Computer) { return [WMIClass]'root\default:StdRegProv' }
        $provider = Get-WmiObject StdRegProv -Namespace root\default -ComputerName $Computer -List -ErrorAction Stop
        if ($provider) { return $provider }
        return [WMI]"\\$Computer\root\default:StdRegProv"
    } catch { return $null }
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
            if ($value -is [byte[]]) {
                return ($value | ForEach-Object { $_.ToString('X2') }) -join ''
            }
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


function Invoke-BasicRegistrySetValueCheck {
    param([string]$Computer, [string]$KeyPath, [string]$ValueName, [string]$Value, [string]$KeyType = 'REG_SZ')
    $verification = 'registrykeyvalueset'
    if ([string]::IsNullOrWhiteSpace($KeyPath) -or [string]::IsNullOrWhiteSpace($ValueName)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Missing registry key path or value name'
    }
    $parsed = Split-RemoteScannerRegistryPath -KeyPath $KeyPath
    if ($null -eq $parsed) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Invalid registry key path'
    }
    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($NativePath, $ValueName, $Value, $KeyType)
        try {
            $type = switch ($KeyType.ToUpperInvariant()) {
                'REG_DWORD' { 'DWord' }
                'REG_QWORD' { 'QWord' }
                'REG_BINARY' { 'Binary' }
                'REG_EXPAND_SZ' { 'ExpandString' }
                'REG_MULTI_SZ' { 'MultiString' }
                default { 'String' }
            }
            $valueObject = [string]$Value
            if ($type -eq 'DWord') { $valueObject = [uint32]$Value }
            if ($type -eq 'QWord') { $valueObject = [uint64]$Value }
            if ($type -eq 'Binary') {
                $hex = ([string]$Value).Replace(' ', '')
                if ($hex.Length % 2 -ne 0) { throw 'Binary registry value must contain an even number of hex digits' }
                $bytes = [byte[]]::new($hex.Length / 2)
                for ($i = 0; $i -lt $bytes.Length; $i++) { $bytes[$i] = [Convert]::ToByte($hex.Substring($i * 2, 2), 16) }
                $valueObject = $bytes
            }
            if ($type -eq 'MultiString') { $valueObject = [string[]]([string]$Value -split '\r?\n') }
            Set-ItemProperty -LiteralPath $NativePath -Name $ValueName -Value $valueObject -Type $type -Force -ErrorAction Stop
            return 'SUCCESS'
        } catch { return "ERROR: $($_.Exception.Message)" }
    } -ArgumentList @($parsed.NativePath, $ValueName, $Value, $KeyType)
    if ($nativeResult -eq 'SUCCESS') {
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $KeyPath -Comment "Registry value $ValueName set"
    }
    if ($nativeResult -like 'ERROR:*') {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment $nativeResult
    }
    if ($KeyType.ToUpperInvariant() -ne 'REG_SZ') {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'CIM fallback currently supports REG_SZ writes only'
    }
    $provider = Get-RemoteScannerRegistryProvider -Computer $Computer
    if (-not $provider) { return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Could not connect to computer' }
    try {
        $result = $provider.SetStringValue([uint32]$parsed.Hive, $parsed.SubKey, $ValueName, $Value)
        if ([int]$result.ReturnValue -eq 0) {
            return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $KeyPath -Comment "Registry value $ValueName set"
        }
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment "SetStringValue returned $($result.ReturnValue)"
    } catch {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment "Registry write failed: $($_.Exception.Message)"
    }
}

function Invoke-BasicFailedSystemApplicationsCheck {
    param([string]$Computer, [string]$RegistryPath)
    $verification = 'failedsystemapplications'
    if ([string]::IsNullOrWhiteSpace($RegistryPath)) {
        $RegistryPath = 'HKLM:\SOFTWARE\Microsoft\SMS\Mobile Client\Software Distribution\Execution History\System'
    }
    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($RegistryPath)
        try {
            $failed = @()
            if (Test-Path -LiteralPath $RegistryPath -ErrorAction SilentlyContinue) {
                foreach ($package in @(Get-ChildItem -LiteralPath $RegistryPath -ErrorAction SilentlyContinue)) {
                    foreach ($entry in @(Get-ChildItem -LiteralPath $package.PSPath -ErrorAction SilentlyContinue)) {
                        $property = Get-ItemProperty -LiteralPath $entry.PSPath -Name '_State' -ErrorAction SilentlyContinue
                        $stateProperty = $property.PSObject.Properties['_State']
                        if ($stateProperty -and [string]$stateProperty.Value -eq 'Failure') {
                            $failed += @{ PackageId = [string]$package.PSChildName; State = 'Failure' }
                        }
                    }
                }
            }
            return @{ QuerySucceeded = $true; FailedPackages = $failed }
        } catch { return $null }
    } -ArgumentList @($RegistryPath)
    if ($null -eq $nativeResult) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name 'Could not query registry' -Comment ''
    }
    $events = @()
    $failed = @()
    if ($nativeResult.FailedPackages) { $failed = @($nativeResult.FailedPackages) }
    foreach ($item in $failed) {
        if (-not $item) { continue }
        $events += New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name ([string]$item.PackageId) -Comment 'Failure'
    }
    if ($failed.Count -gt 0) {
        $events += New-BasicCheckEvent -Result 'failure' -Verification $verification `
            -Name 'Failed system programs detected in SMS execution history' -Comment ([string]$failed.Count)
    } else {
        $events += New-BasicCheckEvent -Result 'success' -Verification $verification `
            -Name 'No failed system programs detected in SMS execution history' -Comment '0'
    }
    return $events
}

function Invoke-BasicRegistryDeleteValueCheck {
    param([string]$Computer, [string]$KeyPath, [string]$ValueName)
    $verification = 'registrykeydeletevalue'
    if ([string]::IsNullOrWhiteSpace($KeyPath) -or [string]::IsNullOrWhiteSpace($ValueName)) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Missing registry key path or value name'
    }
    $parsed = Split-RemoteScannerRegistryPath -KeyPath $KeyPath
    if ($null -eq $parsed) {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Invalid registry key path'
    }
    $nativeResult = Invoke-RemotePowerShellCommand -Computer $Computer -Local (Test-RemoteScannerLocalComputer -Computer $Computer) -ScriptBlock {
        param($NativePath, $ValueName)
        try {
            $property = Get-ItemProperty -LiteralPath $NativePath -Name $ValueName -ErrorAction SilentlyContinue
            if ($null -eq $property) { return 'NOTFOUND' }
            Remove-ItemProperty -LiteralPath $NativePath -Name $ValueName -Force -ErrorAction Stop
            return 'SUCCESS'
        } catch { return "ERROR: $($_.Exception.Message)" }
    } -ArgumentList @($parsed.NativePath, $ValueName)
    if ($nativeResult -eq 'SUCCESS') {
        return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $KeyPath -Comment "Registry value $ValueName deleted"
    }
    if ($nativeResult -eq 'NOTFOUND') {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Registry value does not exist'
    }
    if ($nativeResult -like 'ERROR:*') {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment $nativeResult
    }
    $provider = Get-RemoteScannerRegistryProvider -Computer $Computer
    if (-not $provider) { return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment 'Could not connect to computer' }
    try {
        $result = $provider.DeleteValue([uint32]$parsed.Hive, $parsed.SubKey, $ValueName)
        if ([int]$result.ReturnValue -eq 0) {
            return New-BasicCheckEvent -Result 'success' -Verification $verification -Name $KeyPath -Comment "Registry value $ValueName deleted"
        }
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment "DeleteValue returned $($result.ReturnValue)"
    } catch {
        return New-BasicCheckEvent -Result 'failure' -Verification $verification -Name $KeyPath -Comment "Registry delete failed: $($_.Exception.Message)"
    }
}
