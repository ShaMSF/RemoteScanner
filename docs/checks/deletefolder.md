# deletefolder

**Status:** PowerShell implemented

## Description

Deletes a folder at the target path.

## What it does

Deletes a folder at the target path.

## Example

```xml
<check name="Example deletefolder" type="deletefolder" foldername="C:\Temp\examplefolder" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 323
- PowerShell dispatcher: checks\BasicChecks.ps1
