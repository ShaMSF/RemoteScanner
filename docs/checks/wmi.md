# wmi

**Status:** PowerShell implemented

## Description

Opens a remote CIM/DCOM or WMI/DCOM session to verify WMI authentication.

## What it does

Opens a remote CIM/DCOM or WMI/DCOM session to verify WMI authentication.

## Example

```xml
<check name="CIM/WMI Connection" type="wmi" description="Open a remote CIM/DCOM or WMI/DCOM session" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- PowerShell dispatcher: checks\BasicChecks.ps1
