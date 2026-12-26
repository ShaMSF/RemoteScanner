# logicalsharesecurity

**Status:** PowerShell implemented

## Description

Checks a share's DACL for a matching domain/user ACE and access mask using Win32_LogicalShareSecuritySetting.

## What it does

Checks a share's DACL for a matching domain/user ACE and access mask using Win32_LogicalShareSecuritySetting.

## Example

```xml
<check name="Example logicalsharesecurity" type="logicalsharesecurity" sharename="C$" domain="CONTOSO" username="ExampleUser" mask="2032127" />
```

## Success and failure

success=matching share ACE and mask; failure=missing ACE; pass=True; see tests/LogicalShareSecurityCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 288
- PowerShell dispatcher: checks\BasicChecks.ps1
