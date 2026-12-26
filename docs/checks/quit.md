# quit

**Status:** PowerShell implemented

## Description

Writes the final All Done event and requests that the scanner stop.

## What it does

Writes the final All Done event and requests that the scanner stop.

## Example

```xml
<check name="Example quit" type="quit"  />
```

## Success and failure

success=success; failure=N/A; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 368
- PowerShell dispatcher: checks\BasicChecks.ps1
