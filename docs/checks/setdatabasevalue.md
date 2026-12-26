# setdatabasevalue

**Status:** Deferred legacy VBS node

## Description

Legacy VBS check/node; its exact behavior is defined by the cited scanner.vbs dispatcher and reusable function.

## What it does

Legacy VBS check/node; its exact behavior is defined by the cited scanner.vbs dispatcher and reusable function.

## Example

```xml
<setdatabasevalue dbserver="IAUNSW456" dbdatabase="admin" dbtable="sccmmigration" dbkey="name" dbupdatefield="status" dbfieldvalue="Investigating" />
```

## Success and failure

Not audited in the PowerShell batch; this node remains deferred.

## Source

- RemoteScanner_Old\scanner.vbs dispatcher line(s): 190
