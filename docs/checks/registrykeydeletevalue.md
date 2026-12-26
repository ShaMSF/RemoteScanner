# registrykeydeletevalue

**Status:** PowerShell implemented

## Description

Deletes a registry value.

## What it does

Deletes a registry value.

## Example

```xml
<check name="Example registrykeydeletevalue" type="registrykeydeletevalue" name="Example" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 404
- PowerShell dispatcher: checks\BasicChecks.ps1
