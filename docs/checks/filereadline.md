# filereadline

**Status:** PowerShell implemented

## Description

Finds and returns a case-sensitive matching line from a file.

## What it does

Finds and returns a case-sensitive matching line from a file.

## Example

```xml
<check name="Example filereadline" type="filereadline" filename="C:\Temp\example.txt" searchstring="exact-line" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 249
- PowerShell dispatcher: checks\BasicChecks.ps1
