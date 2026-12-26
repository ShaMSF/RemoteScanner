# servicestartmodeerror

**Status:** PowerShell implemented

## Description

Inverted service start-mode error check.

## What it does

Inverted service start-mode error check.

## Example

```xml
<check name="Example servicestartmodeerror" type="servicestartmodeerror" name="Example" />
```

## Success and failure

success=failure; failure=success; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 214
- PowerShell dispatcher: checks\BasicChecks.ps1
