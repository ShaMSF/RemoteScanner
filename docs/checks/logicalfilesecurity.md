# logicalfilesecurity

**Status:** PowerShell implemented

## Description

Checks a file's DACL for a matching domain/user ACE and access mask using Win32_LogicalFileSecuritySetting.

## What it does

Checks a file's DACL for a matching domain/user ACE and access mask using Win32_LogicalFileSecuritySetting.

## Example

```xml
<check name="Example logicalfilesecurity" type="logicalfilesecurity" filename="C:\Temp\example.txt" domain="CONTOSO" username="ExampleUser" mask="2032127" />
```

## Success and failure

success=matching ACE and mask; failure=missing ACE; pass=True; see tests/LogicalFileSecurityCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 282
- PowerShell dispatcher: checks\BasicChecks.ps1
