# getcomputername

**Status:** PowerShell implemented

## Description

Retrieves the target computer's caption/name from Win32_ComputerSystem and returns it as a successful check event.

## What it does

Retrieves the target computer's caption/name from Win32_ComputerSystem and returns it as a successful check event.

## Example

```xml
<check name="Example getcomputername" type="getcomputername" />
```

## Success and failure

success=local computer caption; failure=invalid host; pass=True; see tests/GetComputerNameCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 460
- PowerShell dispatcher: checks\BasicChecks.ps1
