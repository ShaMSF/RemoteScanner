# filecontainsstringinlastlines

**Status:** PowerShell implemented

## Description

Searches only the last N lines of a file.

## What it does

Searches only the last N lines of a file.

## Example

```xml
<check name="Example filecontainsstringinlastlines" type="filecontainsstringinlastlines" filename="C:\Temp\example.txt" searchstring="needle" lastlines="10" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 304
- PowerShell dispatcher: checks\BasicChecks.ps1
