# registrykeyexists

**Status:** PowerShell implemented

## Description

Checks whether a registry key exists.

## What it does

Checks whether a registry key exists.

## Example

```xml
<check name="Example registrykeyexists" type="registrykeyexists" keypath="HKCU:\Software\Example" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- PowerShell dispatcher: checks\BasicChecks.ps1
