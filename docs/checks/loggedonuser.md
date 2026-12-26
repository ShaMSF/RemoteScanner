# loggedonuser

**Status:** PowerShell implemented

## Description

Reads the logged-on user from Win32_ComputerSystem.

## What it does

Reads the logged-on user from Win32_ComputerSystem.

## Example

```xml
<check name="Logged On User" type="loggedonuser" description="Read Win32_ComputerSystem UserName" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 408
- PowerShell dispatcher: checks\BasicChecks.ps1
