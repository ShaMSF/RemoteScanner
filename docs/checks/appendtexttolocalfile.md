# appendtexttolocalfile

**Status:** PowerShell implemented

## Description

Appends text to a local or UNC file unless the text is already present, using case-insensitive duplicate detection.

## What it does

Appends text to a local or UNC file unless the text is already present, using case-insensitive duplicate detection.

## Example

```xml
<check name="Example appendtexttolocalfile" type="appendtexttolocalfile" filename="C:\Temp\hosts.txt" text="10.0.0.1 example-host" />
```

## Success and failure

success=append and duplicate detection; failure=missing file; pass=True; see tests/AppendTextToLocalFileCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 342
- PowerShell dispatcher: checks\BasicChecks.ps1
