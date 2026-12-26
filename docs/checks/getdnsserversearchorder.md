# getdnsserversearchorder

**Status:** PowerShell implemented

## Description

Returns adapter service name and DNS server search-order values from Win32_NetworkAdapterConfiguration for an optional WQL query.

## What it does

Returns adapter service name and DNS server search-order values from Win32_NetworkAdapterConfiguration for an optional WQL query.

## Example

```xml
<check name="Example getdnsserversearchorder" type="getdnsserversearchorder" query="where IPEnabled=true" />
```

## Success and failure

success=local DNS search order and FailureSummary; failure=missing adapter; pass=True; see tests/GetDnsServerSearchOrderCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 392
- PowerShell dispatcher: checks\BasicChecks.ps1
