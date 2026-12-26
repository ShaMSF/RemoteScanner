# wmiobjectsdatahealth

**Status:** PowerShell implemented

## Description

Checks the WMI repository objects.data file age, with an optional path override for fresh and missing-file tests.

## What it does

Checks the WMI repository objects.data file age, with an optional path override for fresh and missing-file tests.

## Example

```xml
<check name="Example wmiobjectsdatahealth" type="wmiobjectsdatahealth" path="C:\Windows\system32\wbem\repository\OBJECTS.DATA" />
```

## Success and failure

success=fresh file; failure=missing legacy path; pass=True; see tests/WmiObjectsDataHealthCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 446
- PowerShell dispatcher: checks\BasicChecks.ps1
