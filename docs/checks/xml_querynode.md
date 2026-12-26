# xml_querynode

**Status:** PowerShell implemented

## Description

Evaluates an XML XPath query and selects the true or false action from the node count.

## What it does

Evaluates an XML XPath query and selects the true or false action from the node count.

## Example

```xml
<check name="Example xml_querynode" type="xml_querynode" query="/scanner/groups/group/check" trueaction="ping" falseaction="wmi" />
```

## Success and failure

success=success; failure=failure; pass=True; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 366
- PowerShell dispatcher: checks\BasicChecks.ps1
