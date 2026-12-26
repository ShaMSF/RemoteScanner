# registrykeymulticontains

**Status:** PowerShell implemented

## Description

Checks a REG_MULTI_SZ value for a case-insensitive entry.

## What it does

Checks a REG_MULTI_SZ value for a case-insensitive entry.

## Example

```xml
<check name="Example registrykeymulticontains" type="registrykeymulticontains" name="HKCU:\Software\Example\MultiValue" keyvalue="expected-entry" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 184
- PowerShell dispatcher: checks\BasicChecks.ps1
