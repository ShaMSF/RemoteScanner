# servicestate

**Status:** PowerShell implemented

## Description

Checks whether a Windows service is in the expected state.

## What it does

Checks whether a Windows service is in the expected state.

## Example

```xml
<check name="Example servicestate" type="servicestate" name="Example" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 198
- PowerShell dispatcher: checks\BasicChecks.ps1
