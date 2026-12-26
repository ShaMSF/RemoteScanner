# servicestop

**Status:** PowerShell implemented

## Description

Stops a Windows service.

## What it does

Stops a Windows service.

## Example

```xml
<check name="Example servicestop" type="servicestop" name="Example" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 204
- PowerShell dispatcher: checks\BasicChecks.ps1
