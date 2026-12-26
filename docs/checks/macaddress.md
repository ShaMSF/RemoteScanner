# macaddress

**Status:** PowerShell implemented

## Description

Returns the service name and MAC address from Win32_NetworkAdapterConfiguration for an optional WQL query.

## What it does

Returns the service name and MAC address from Win32_NetworkAdapterConfiguration for an optional WQL query.

## Example

```xml
<check name="Example macaddress" type="macaddress" query="where IPEnabled=true" />
```

## Success and failure

success=local adapter service/MAC; failure=missing adapter; pass=True; see tests/MacAddressCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 396
- PowerShell dispatcher: checks\BasicChecks.ps1
