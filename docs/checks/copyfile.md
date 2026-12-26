# copyfile

**Status:** PowerShell implemented

## Description

Copies a local project/absolute/UNC file to a local or UNC destination.

## What it does

Copies a local project/absolute/UNC file to a local or UNC destination.

## Example

```xml
<check name="Example copyfile" type="copyfile" name=".\scripts\example.txt" destination="\\server\C$\Temp\example.txt" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 315
- PowerShell dispatcher: checks\BasicChecks.ps1
