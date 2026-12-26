# psexec

**Status:** PowerShell implemented

## Description

Runs a command through Sysinternals PsExec and checks its exit code.

## What it does

Runs a command through Sysinternals PsExec and checks its exit code.

## Example

```xml
<check name="Example psexec" type="psexec" name="Example" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 327
- PowerShell dispatcher: checks\BasicChecks.ps1
