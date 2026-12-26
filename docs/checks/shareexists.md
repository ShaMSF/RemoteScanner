# shareexists

**Status:** PowerShell implemented

## Description

Checks whether a Windows share exists.

## What it does

Checks whether a Windows share exists.

## Example

```xml
<check name="Example shareexists" type="shareexists" name="C$" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 228
- PowerShell dispatcher: checks\BasicChecks.ps1
