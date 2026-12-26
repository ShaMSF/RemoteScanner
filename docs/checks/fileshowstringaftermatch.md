# fileshowstringaftermatch

**Status:** PowerShell implemented

## Description

Finds a case-insensitive text match in a file and returns the text after it, preserving the legacy 10S01 success filter and no-match behavior.

## What it does

Finds a case-insensitive text match in a file and returns the text after it, preserving the legacy 10S01 success filter and no-match behavior.

## Example

```xml
<check name="Example fileshowstringaftermatch" type="fileshowstringaftermatch" filename="C:\Temp\example.log" searchstring="needle" />
```

## Success and failure

success=10S01 match and post-match extraction; failure=non-10S01 match and missing file; pass=True; see tests/FileShowStringAfterMatchCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 247
- PowerShell dispatcher: checks\BasicChecks.ps1
