# computerinfo

**Status:** PowerShell implemented

## Description

Reads computer name, operating-system caption, version, and build information.

## What it does

Reads computer name, operating-system caption, version, and build information.

## Example

```xml
<check name="Computer and OS Information" type="computerinfo" description="Read computer name, OS caption, and build" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- PowerShell dispatcher: checks\BasicChecks.ps1
