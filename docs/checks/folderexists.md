# folderexists

**Status:** PowerShell implemented

## Description

Checks whether a folder exists at the specified path.

## What it does

Checks whether a folder exists at the specified path.

## Example

```xml
<check name="Example folderexists" type="folderexists" path="C:\Temp\examplefolder" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 164
- PowerShell dispatcher: checks\BasicChecks.ps1
