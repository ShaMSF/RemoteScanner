# sleep

**Status:** PowerShell implemented

## Description

Waits for the specified number of seconds.

## What it does

Waits for the specified number of seconds.

## Example

```xml
<check name="Example sleep" type="sleep" time="5" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 362
- PowerShell dispatcher: checks\BasicChecks.ps1
