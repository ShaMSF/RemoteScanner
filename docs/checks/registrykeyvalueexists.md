# registrykeyvalueexists

**Status:** PowerShell implemented

## Description

Checks whether a registry value exists.

## What it does

Checks whether a registry value exists.

## Example

```xml
<check name="Example registrykeyvalueexists" type="registrykeyvalueexists" keypath="HKCU:\Software\Example" value="ExampleValue" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- PowerShell dispatcher: checks\BasicChecks.ps1
