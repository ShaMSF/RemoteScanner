# domainrole

**Status:** PowerShell implemented

## Description

Maps Win32_ComputerSystem DomainRole values to standalone/member workstation/server and domain-controller role names.

## What it does

Maps Win32_ComputerSystem DomainRole values to standalone/member workstation/server and domain-controller role names.

## Example

```xml
<check name="Example domainrole" type="domainrole" />
```

## Success and failure

success=standalone workstation mapping; failure=invalid host; pass=True; see tests/DomainRoleCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 298
- PowerShell dispatcher: checks\BasicChecks.ps1
