# environmentvariablevaluecontains

**Status:** PowerShell implemented

## Description

Checks whether an environment-variable value contains a substring.

## What it does

Checks whether an environment-variable value contains a substring.

## Example

```xml
<check name="Example environmentvariablevaluecontains" type="environmentvariablevaluecontains" name="COMPUTERNAME" substring="POI" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 265
- PowerShell dispatcher: checks\BasicChecks.ps1
