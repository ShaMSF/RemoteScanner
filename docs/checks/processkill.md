# processkill

**Status:** PowerShell implemented

## Description

Kills a process by name or process ID.

## What it does

Kills a process by name or process ID.

## Example

```xml
<check name="Example processkill" type="processkill" name="Example" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 234
- PowerShell dispatcher: checks\BasicChecks.ps1
