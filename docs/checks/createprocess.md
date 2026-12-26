# createprocess

**Status:** PowerShell implemented

## Description

Creates a hidden process on the target computer and returns the new process ID on success.

## What it does

Creates a hidden process on the target computer and returns the new process ID on success.

## Example

```xml
<check name="Example createprocess" type="createprocess" command="cmd.exe /c echo hello" />
```

## Success and failure

success=created process ID; failure=invalid command; pass=True; see tests/CreateProcessCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 231
- PowerShell dispatcher: checks\BasicChecks.ps1
