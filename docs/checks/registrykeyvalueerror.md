# registrykeyvalueerror

**Status:** PowerShell implemented

## Description

Compares a registry value and reports the actual value on match/mismatch.

## What it does

Compares a registry value and reports the actual value on match/mismatch.

## Example

```xml
<check name="Example registrykeyvalueerror" type="registrykeyvalueerror" name="HKCU:\Software\Example\Value" keytype="REG_SZ" keyvalue="expected" errorifkeydoesnotexist="true" />
```

## Success and failure

success=failure; failure=success; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 192
- PowerShell dispatcher: checks\BasicChecks.ps1
