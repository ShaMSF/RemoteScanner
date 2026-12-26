# copyfolder

**Status:** PowerShell implemented

## Description

Copies a local project/absolute/UNC folder beneath an existing destination folder.

## What it does

Copies a local project/absolute/UNC folder beneath an existing destination folder.

## Example

```xml
<check name="Example copyfolder" type="copyfolder" source=".\scripts\examplefolder" destination="\\server\C$\Temp" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 319
- PowerShell dispatcher: checks\BasicChecks.ps1
