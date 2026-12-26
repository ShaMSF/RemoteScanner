# drivesize

**Status:** PowerShell implemented

## Description

Reports fixed-disk size in rounded MB.

## What it does

Reports fixed-disk size in rounded MB.

## Example

```xml
<check name="Example drivesize" type="drivesize" driveletter="C:" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 308
- PowerShell dispatcher: checks\BasicChecks.ps1
