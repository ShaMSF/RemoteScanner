# remotefolderexists

**Status:** PowerShell implemented

## Description

Checks for a folder on a remote target using the remote-folder path rules.

## What it does

Checks for a folder on a remote target using the remote-folder path rules.

## Example

```xml
<check name="Example remotefolderexists" type="remotefolderexists" path="\\server\share\examplefolder" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 416
- PowerShell dispatcher: checks\BasicChecks.ps1
