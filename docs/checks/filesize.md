# filesize

**Status:** PowerShell implemented

## Description

Reports a file size in rounded KB, optionally comparing an expected size.

## What it does

Reports a file size in rounded KB, optionally comparing an expected size.

## Example

```xml
<check name="Example filesize" type="filesize" name="C:\Temp\example.bin" size="1024" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 170
- PowerShell dispatcher: checks\BasicChecks.ps1
