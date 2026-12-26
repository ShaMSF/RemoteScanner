# ping

**Status:** PowerShell implemented

## Description

Tests whether the target computer responds to network ping, with a WMI ping fallback.

## What it does

Tests whether the target computer responds to network ping, with a WMI ping fallback.

## Example

```xml
<check name="Ping" type="ping" description="Test-Connection with WMI ping fallback" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- PowerShell dispatcher: checks\BasicChecks.ps1
