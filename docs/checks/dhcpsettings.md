# dhcpsettings

**Status:** PowerShell implemented

## Description

Returns adapter service name, DHCP enabled state, and DHCP server values from Win32_NetworkAdapterConfiguration for an optional WQL query.

## What it does

Returns adapter service name, DHCP enabled state, and DHCP server values from Win32_NetworkAdapterConfiguration for an optional WQL query.

## Example

```xml
<check name="Example dhcpsettings" type="dhcpsettings" query="where IPEnabled=true" />
```

## Success and failure

success=local DHCP settings; failure=missing adapter; pass=True; see tests/DhcpSettingsCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 394
- PowerShell dispatcher: checks\BasicChecks.ps1
