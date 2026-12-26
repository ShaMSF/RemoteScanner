# deleteoldfiles

**Status:** PowerShell implemented

## Description

Deletes files in a folder whose last-modified age exceeds maxage days and returns one event per file; recent files are left untouched.

## What it does

Deletes files in a folder whose last-modified age exceeds maxage days and returns one event per file; recent files are left untouched.

## Example

```xml
<check name="Example deleteoldfiles" type="deleteoldfiles" path="C:\Temp\folder" maxage="30" />
```

## Success and failure

success=old file deleted and recent file retained; failure=missing folder; pass=True; see tests/DeleteOldFilesCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 478
- PowerShell dispatcher: checks\BasicChecks.ps1
