# servicestart

**Status:** PowerShell implemented

## Description

Starts a Windows service.

## What it does

Starts a Windows service.

## Example

```xml
<check name="Example servicestart" type="servicestart" name="Example" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 207
- PowerShell dispatcher: checks\BasicChecks.ps1
