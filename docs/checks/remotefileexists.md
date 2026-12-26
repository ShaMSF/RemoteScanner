# remotefileexists

**Status:** PowerShell implemented

## Description

Checks for a file on a remote target using the remote-file path rules.

## What it does

Checks for a file on a remote target using the remote-file path rules.

## Example

```xml
<check name="Example remotefileexists" type="remotefileexists" path="\\server\share\example.txt" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 418
- PowerShell dispatcher: checks\BasicChecks.ps1
