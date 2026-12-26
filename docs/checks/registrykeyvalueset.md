# registrykeyvalueset

**Status:** PowerShell implemented

## Description

Creates or updates a registry value.

## What it does

Creates or updates a registry value.

## Example

```xml
<check name="Example registrykeyvalueset" type="registrykeyvalueset" keypath="HKCU:\Software\Example" value="ExampleValue" keytype="REG_SZ" keyvalue="example" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 179
- PowerShell dispatcher: checks\BasicChecks.ps1
