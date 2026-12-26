# reboot

**Status:** PowerShell implemented

## Description

Reboots the target; force=true uses the forced-reboot flag.

## What it does

Reboots the target; force=true uses the forced-reboot flag.

## Example

```xml
<check name="Example reboot" type="reboot" force="false" dryrun="true" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 311
- PowerShell dispatcher: checks\BasicChecks.ps1
