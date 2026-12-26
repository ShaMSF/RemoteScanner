# eventlogerrorcount

**Status:** PowerShell implemented

## Description

Counts Error events in a Windows log over a time window; defaults to 24 hours.

## What it does

Counts Error events in a Windows log over a time window; defaults to 24 hours.

## Example

```xml
<check name="Example eventlogerrorcount" type="eventlogerrorcount" logfile="Application" hours="24" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 466
- PowerShell dispatcher: checks\BasicChecks.ps1
