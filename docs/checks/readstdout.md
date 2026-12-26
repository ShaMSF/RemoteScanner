# readstdout

**Status:** PowerShell implemented

## Description

Runs a command, captures stdout, and searches it case-insensitively.

## What it does

Runs a command, captures stdout, and searches it case-insensitively.

## Example

```xml
<check name="Example readstdout" type="readstdout" name="echo hello" searchstring="hello" msgsuccess="found" msgfailure="not found" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 269
- PowerShell dispatcher: checks\BasicChecks.ps1
