# ipsubnet

**Status:** PowerShell implemented

## Description

Finds an IP-enabled adapter address and calculates its network address by bitwise-ANDing the IPv4 address with the adapter subnet mask.

## What it does

Finds an IP-enabled adapter address and calculates its network address by bitwise-ANDing the IPv4 address with the adapter subnet mask.

## Example

```xml
<check name="Example ipsubnet" type="ipsubnet" ipaddress="192.168.1.10" />
```

## Success and failure

success=local subnet calculation; failure=unmatched address; pass=True; see tests/IpSubnetCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 294
- PowerShell dispatcher: checks\BasicChecks.ps1
