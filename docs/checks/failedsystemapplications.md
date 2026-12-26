# failedsystemapplications

**Status:** PowerShell implemented

## Description

Enumerates SMS system execution-history registry keys and reports each Failure state plus the failed-program count; an optional registry path supports fixtures.

## What it does

Enumerates SMS system execution-history registry keys and reports each Failure state plus the failed-program count; an optional registry path supports fixtures.

## Example

```xml
<check name="Example failedsystemapplications" type="failedsystemapplications" registrypath="HKCU:\RemoteScannerTests\FailedSystemApplications" />
```

## Success and failure

success=registry Failure fixture count=1; non-failure fixture count=0; pass=True; see tests/FailedSystemApplicationsCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 468
- PowerShell dispatcher: checks\BasicChecks.ps1
