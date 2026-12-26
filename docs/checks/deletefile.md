# deletefile

**Status:** PowerShell implemented

## Description

Deletes a file at the target path.

## What it does

Deletes a file at the target path.

## Example

```xml
<check name="Example deletefile" type="deletefile" filename="C:\Temp\example.txt" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 325
- PowerShell dispatcher: checks\BasicChecks.ps1
