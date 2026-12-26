# processrunning

**Status:** PowerShell implemented

## Description

Checks whether a process is running.

## What it does

Checks whether a process is running.

## Example

```xml
<check name="Example processrunning" type="processrunning" name="Example" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 237
- PowerShell dispatcher: checks\BasicChecks.ps1
