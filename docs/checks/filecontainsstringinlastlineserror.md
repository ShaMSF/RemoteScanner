# filecontainsstringinlastlineserror

**Status:** PowerShell implemented

## Description

Inverted last-lines file-content error search.

## What it does

Inverted last-lines file-content error search.

## Example

```xml
<check name="Example filecontainsstringinlastlineserror" type="filecontainsstringinlastlineserror" filename="C:\Temp\example.txt" searchstring="needle" lastlines="10" />
```

## Success and failure

success=failure; failure=success; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 306
- PowerShell dispatcher: checks\BasicChecks.ps1
