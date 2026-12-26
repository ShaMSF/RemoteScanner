# environmentvariablevalue

**Status:** PowerShell implemented

## Description

Reads or compares an environment-variable value.

## What it does

Reads or compares an environment-variable value.

## Example

```xml
<check name="Example environmentvariablevalue" type="environmentvariablevalue" name="COMPUTERNAME" envvalue="expected-value" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 261
- PowerShell dispatcher: checks\BasicChecks.ps1
