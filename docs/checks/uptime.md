# uptime

**Status:** PowerShell implemented

## Description

Reads the last boot time and calculates computer uptime.

## What it does

Reads the last boot time and calculates computer uptime.

## Example

```xml
<check name="Uptime / Last Boot Time" type="uptime" description="Read LastBootupTime and calculate uptime" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- PowerShell dispatcher: checks\BasicChecks.ps1
