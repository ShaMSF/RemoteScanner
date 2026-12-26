# registrykeyvalue

**Status:** PowerShell implemented

## Description

Reads and compares a registry value.

## What it does

Reads and compares a registry value.

## Example

```xml
<check name="Example registrykeyvalue" type="registrykeyvalue" keypath="HKCU:\Software\Example" value="ExampleValue" keytype="REG_SZ" expected="expected-text" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 174
- PowerShell dispatcher: checks\BasicChecks.ps1
