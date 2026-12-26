# filedatemodified

**Status:** PowerShell implemented

## Description

Reports or compares a file modification date.

## What it does

Reports or compares a file modification date.

## Example

```xml
<check name="Example filedatemodified" type="filedatemodified" name="C:\Temp\example.txt" datemodified="2026-01-01T00:00:00Z" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 160
- PowerShell dispatcher: checks\BasicChecks.ps1
