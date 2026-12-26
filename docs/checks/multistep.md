# multistep

**Status:** PowerShell orchestration implemented

## Description

Runs an ordered list of checks and stops at the first failure unless a step allows continuing.

## What it does

Runs an ordered list of checks and stops at the first failure unless a step allows continuing.

## Example

```xml
<check name="Example multistep" type="multistep" steps="ping|wmi|registrykeyexists|fileexists|servicestate" />
```

## Success and failure

success=success (deterministic and random success); failure=failure (random stop-on-file-failure); pass=True; see multistep-audit.md; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- PowerShell dispatcher: checks\BasicChecks.ps1
