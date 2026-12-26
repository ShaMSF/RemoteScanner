# verifydnstocomputername

**Status:** PowerShell implemented

## Description

Compares the CIM computer name with the target computer name and reports DNS Error on mismatch.

## What it does

Compares the CIM computer name with the target computer name and reports DNS Error on mismatch.

## Example

```xml
<check name="Example verifydnstocomputername" type="verifydnstocomputername" />
```

## Success and failure

success=local computer name match; failure=name mismatch; pass=True; see tests/VerifyDnsToComputerNameCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 332
- PowerShell dispatcher: checks\BasicChecks.ps1
