# filecontainsstring

**Status:** PowerShell implemented

## Description

Searches file contents case-insensitively for a string.

## What it does

Searches file contents case-insensitively for a string.

## Example

```xml
<check name="Example filecontainsstring" type="filecontainsstring" filename="C:\Temp\example.txt" searchstring="needle" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 245
- PowerShell dispatcher: checks\BasicChecks.ps1
