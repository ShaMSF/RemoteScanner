# smswmiquery

**Status:** Deferred with SMS/AD

## Description

SMS 2003

## What it does

SMS 2003

## Example

```xml
<smswmiquery query="select * from sms_r_system where name = &#x27;%COMPUTERNAME%&#x27; and client=1" host="IAUNSW456" sitename="PRD" />
```

## Success and failure

Not audited in the PowerShell batch; this node remains deferred.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 348
