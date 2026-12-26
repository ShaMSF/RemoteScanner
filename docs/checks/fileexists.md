# fileexists

**Status:** PowerShell implemented

## Description

Checks whether a file exists at the specified path.

## What it does

Checks whether a file exists at the specified path.

## Example

```xml
<check name="Example fileexists" type="fileexists" path="C:\Temp\example.txt" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 149
- PowerShell dispatcher: checks\BasicChecks.ps1
