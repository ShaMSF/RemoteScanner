# shutdown

**Status:** PowerShell implemented

## Description

Shuts down the target; force=true uses the forced-shutdown flag.

## What it does

Shuts down the target; force=true uses the forced-shutdown flag.

## Example

```xml
<check name="Example shutdown" type="shutdown" force="false" dryrun="true" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 313
- PowerShell dispatcher: checks\BasicChecks.ps1
