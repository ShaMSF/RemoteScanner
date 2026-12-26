# environmentvariableexists

**Status:** PowerShell implemented

## Description

Checks whether an environment variable exists and returns its value.

## What it does

Checks whether an environment variable exists and returns its value.

## Example

```xml
<check name="Example environmentvariableexists" type="environmentvariableexists" name="COMPUTERNAME" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 255
- PowerShell dispatcher: checks\BasicChecks.ps1
