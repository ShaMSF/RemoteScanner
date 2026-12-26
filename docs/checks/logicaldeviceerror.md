# logicaldeviceerror

**Status:** PowerShell implemented

## Description

Checks CIM logical devices for an Error status.

## What it does

Checks CIM logical devices for an Error status.

## Example

```xml
<check name="Example logicaldeviceerror" type="logicaldeviceerror" name="Example" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 470
- PowerShell dispatcher: checks\BasicChecks.ps1
