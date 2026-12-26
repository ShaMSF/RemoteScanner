# run

**Status:** PowerShell implemented

## Description

Runs a local command in the target session and checks its exit code.

## What it does

Runs a local command in the target session and checks its exit code.

## Example

```xml
<check name="Example run" type="run" cmd="echo hello" wait="true" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 406
- PowerShell dispatcher: checks\BasicChecks.ps1
