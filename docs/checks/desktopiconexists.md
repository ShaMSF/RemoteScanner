# desktopiconexists

**Status:** PowerShell implemented

## Description

Checks for a filename on the logged-on user's desktop, using the legacy Documents and Settings path or an optional modern desktop-path override.

## What it does

Checks for a filename on the logged-on user's desktop, using the legacy Documents and Settings path or an optional modern desktop-path override.

## Example

```xml
<check name="Example desktopiconexists" type="desktopiconexists" filename="icon.txt" desktoppath="C:/Temp/Desktop" />
```

## Success and failure

success=existing desktop file with field1; failure=missing file/no user; pass=True; see tests/DesktopIconExistsCheckTest.ps1; see docs/checks/audit.md and docs/checks/multistep-audit.md.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 420
- PowerShell dispatcher: checks\BasicChecks.ps1
