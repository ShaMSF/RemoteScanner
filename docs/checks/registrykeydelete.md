# registrykeydelete

**Status:** PowerShell implemented

## Description

Deletes a registry key.

## What it does

Deletes a registry key.

## Example

```xml
<check name="Example registrykeydelete" type="registrykeydelete" keypath="HKCU:\Software\Example" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 402
- PowerShell dispatcher: checks\BasicChecks.ps1
