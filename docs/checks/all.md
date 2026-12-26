# all

**Status:** PowerShell orchestration implemented

## Description

Runs the basic scan pipeline: ping, WMI authentication, computer information, logged-on user, uptime, and disk report.

## What it does

Runs the basic scan pipeline: ping, WMI authentication, computer information, logged-on user, uptime, and disk report.

## Example

```xml
<check name="All Basic Checks" type="all" description="Ping, CIM/WMI, logged-on user, uptime, computer info, and disks" />
```

## Success and failure

success=success (all local pipeline); failure=failure (invalid host stopped at ping); pass=True; see multistep-audit.md; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- PowerShell dispatcher: checks\BasicChecks.ps1
