# lastbootuptime

**Status:** PowerShell implemented

## Description

Retrieves the target's last boot time from Win32_OperatingSystem and calculates the current uptime.

## What it does

Retrieves the target's last boot time from Win32_OperatingSystem and calculates the current uptime.

## Example

```xml
<check name="Example lastbootuptime" type="lastbootuptime" />
```

## Success and failure

success=last boot time and uptime; failure=invalid host; pass=True; see tests/LastBootupTimeCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 300
- PowerShell dispatcher: checks\BasicChecks.ps1
