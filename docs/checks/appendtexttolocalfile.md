# appendtexttolocalfile

**Status:** Deferred legacy VBS node

## Description

Generate CCR

## What it does

Generate CCR

## Example

```xml
<appendtexttolocalfile filename="\\%COMPUTERNAME%\admin$\system32\drivers\etc\hosts" text="10.25.222.162   iaunsw179" category="gen" />
```

## Success and failure

Not audited in the PowerShell batch; this node remains deferred.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 342
