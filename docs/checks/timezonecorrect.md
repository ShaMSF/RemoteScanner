# timezonecorrect

**Status:** PowerShell implemented

## Description

Maps the second computer-name character to an Australian timezone and compares the current offset with the legacy expected value; overrides support testing.

## What it does

Maps the second computer-name character to an Australian timezone and compares the current offset with the legacy expected value; overrides support testing.

## Example

```xml
<check name="Example timezonecorrect" type="timezonecorrect" computername="A2-PC" timezoneoffset="600" />
```

## Success and failure

success=NSW/600 mapping; failure=VIC/480 mismatch; pass=True; see tests/TimeZoneCorrectCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 275
- PowerShell dispatcher: checks\BasicChecks.ps1
