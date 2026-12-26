# win32_ntlogevent

**Status:** PowerShell implemented

## Description

PowerShell Get-WinEvent adaptation: returns success events for System entries matching an event code and days-ago window, with ISO timestamps; no matches emit no event.

## What it does

PowerShell Get-WinEvent adaptation: returns success events for System entries matching an event code and days-ago window, with ISO timestamps; no matches emit no event.

## Example

```xml
<check name="Example win32_ntlogevent" type="win32_ntlogevent" eventcode="7036" daysago="1" />
```

## Success and failure

success=real System event matches with field1/field2; no-match=empty; pass=True; see tests/Win32NtLogEventCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 448
- PowerShell dispatcher: checks\BasicChecks.ps1
