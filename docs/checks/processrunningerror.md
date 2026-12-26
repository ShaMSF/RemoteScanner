# processrunningerror

**Status:** PowerShell implemented

## Description

Inverted process-running error check.

## What it does

Inverted process-running error check.

## Example

```xml
<check name="Example processrunningerror" type="processrunningerror" name="Example" />
```

## Success and failure

success=failure; failure=success; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 241
- PowerShell dispatcher: checks\BasicChecks.ps1
