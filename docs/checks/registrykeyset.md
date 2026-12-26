# registrykeyset

**Status:** PowerShell implemented

## Description

Creates a registry key and optional values.

## What it does

Creates a registry key and optional values.

## Example

```xml
<check name="Example registrykeyset" type="registrykeyset" keypath="HKCU:\Software\Example" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- PowerShell dispatcher: checks\BasicChecks.ps1
