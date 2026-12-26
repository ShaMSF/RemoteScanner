# servicestartmode

**Status:** PowerShell implemented

## Description

Checks a Windows service start mode.

## What it does

Checks a Windows service start mode.

## Example

```xml
<check name="Example servicestartmode" type="servicestartmode" name="Example" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 210
- PowerShell dispatcher: checks\BasicChecks.ps1
