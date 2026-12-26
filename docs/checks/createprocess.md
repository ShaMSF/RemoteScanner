# createprocess

**Status:** Deferred legacy VBS node

## Description

Create a process on the remote computer through WMI

## What it does

Create a process on the remote computer through WMI

## Example

```xml
<createprocess name="cmd.exe /c echo HelloFromPython" />
```

## Success and failure

Not audited in the PowerShell batch; this node remains deferred.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 231
