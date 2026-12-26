# scheduledtaskexists

**Status:** PowerShell implemented

## Description

Checks for a scheduled task using Win32_ScheduledJob and Task Scheduler.

## What it does

Checks for a scheduled task using Win32_ScheduledJob and Task Scheduler.

## Example

```xml
<check name="Example scheduledtaskexists" type="scheduledtaskexists" name="Example Task" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 225
- PowerShell dispatcher: checks\BasicChecks.ps1
