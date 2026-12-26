# foldersize

**Status:** PowerShell implemented

## Description

Reports the rounded total size of files beneath a folder in MB.

## What it does

Reports the rounded total size of files beneath a folder in MB.

## Example

```xml
<check name="Example foldersize" type="foldersize" name="C:\Temp\examplefolder" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 167
- PowerShell dispatcher: checks\BasicChecks.ps1
