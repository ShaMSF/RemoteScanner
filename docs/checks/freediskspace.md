# freediskspace

**Status:** PowerShell implemented

## Description

Checks fixed-disk free space against a minimum MB threshold.

## What it does

Checks fixed-disk free space against a minimum MB threshold.

## Example

```xml
<check name="Example freediskspace" type="freediskspace" driveletter="C:" minimumsize="1000" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 302
- PowerShell dispatcher: checks\BasicChecks.ps1
