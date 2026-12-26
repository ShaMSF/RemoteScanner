# disks

**Status:** PowerShell implemented

## Description

Reports fixed-disk free space and size using Win32_LogicalDisk.

## What it does

Reports fixed-disk free space and size using Win32_LogicalDisk.

## Example

```xml
<check name="Disk Report" type="disks" description="Report fixed-disk free space and size" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- PowerShell dispatcher: checks\BasicChecks.ps1
