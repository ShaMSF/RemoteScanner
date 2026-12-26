# createfolder

**Status:** PowerShell implemented

## Description

Creates a folder at the target path.

## What it does

Creates a folder at the target path.

## Example

```xml
<check name="Example createfolder" type="createfolder" foldername="C:\Temp\examplefolder" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 321
- PowerShell dispatcher: checks\BasicChecks.ps1
