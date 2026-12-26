# pingcomputer

**Status:** PowerShell implemented

## Description

Pings the target and reports On-line on success or Unreachable/Request Timed Out on failure.

## What it does

Pings the target and reports On-line on success or Unreachable/Request Timed Out on failure.

## Example

```xml
<check name="Example pingcomputer" type="pingcomputer" />
```

## Success and failure

success=On-line; failure=unreachable host; pass=True; see tests/PingComputerCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 202
- PowerShell dispatcher: checks\BasicChecks.ps1
