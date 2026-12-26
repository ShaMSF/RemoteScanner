# registrykeyexistserror

**Status:** PowerShell implemented

## Description

Inverted registry-key existence error check.

## What it does

Inverted registry-key existence error check.

## Example

```xml
<check name="Example registrykeyexistserror" type="registrykeyexistserror" keypath="HKCU:\Software\Example" />
```

## Success and failure

success=failure; failure=success; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 188
- PowerShell dispatcher: checks\BasicChecks.ps1
