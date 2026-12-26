# connecttowmi

**Status:** PowerShell implemented

## Description

Tests CIM/WMI connectivity to the target and reports integrated authentication on success.

## What it does

Tests CIM/WMI connectivity to the target and reports integrated authentication on success.

## Example

```xml
<check name="Example connecttowmi" type="connecttowmi" />
```

## Success and failure

success=integrated authentication; failure=invalid host; pass=True; see tests/ConnectToWmiCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 296
- PowerShell dispatcher: checks\BasicChecks.ps1
