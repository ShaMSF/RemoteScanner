# oldfiles

**Status:** PowerShell implemented

## Description

Reports files in a folder whose last-modified age exceeds maxage days, returning one event per file.

## What it does

Reports files in a folder whose last-modified age exceeds maxage days, returning one event per file.

## Example

```xml
<check name="Example oldfiles" type="oldfiles" path="C:\Temp\folder" maxage="30" />
```

## Success and failure

success=old and recent file events; failure=missing folder; pass=True; see tests/OldFilesCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 476
- PowerShell dispatcher: checks\BasicChecks.ps1
