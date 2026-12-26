# filecontainserrorstring

**Status:** PowerShell implemented

## Description

Inverted case-insensitive file-content error search.

## What it does

Inverted case-insensitive file-content error search.

## Example

```xml
<check name="Example filecontainserrorstring" type="filecontainserrorstring" filename="C:\Temp\example.txt" searchstring="error" />
```

## Success and failure

success=failure; failure=success; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 251
- PowerShell dispatcher: checks\BasicChecks.ps1
