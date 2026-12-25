# Plug-in checks

`BasicChecks.ps1` defines the initial checks. Each function returns a hashtable with:

- `Result`: `success` or `failure`
- `Verification`: the XML verification name
- `Name`: the detail-pane name
- `Comment`: the detail-pane comment
- `Variables`: optional summary fields (`networkstatus`, `ipaddress`, `field1`, `field2`, `field3`, etc.)

To add a check, add a function here and add a `<check name="..." type="..." />` entry to `config/basic.xml`. The main script dispatches the type through `Invoke-RemoteScannerCheck`.

Remote queries use PowerShell CIM over DCOM first (`New-CimSessionOption -Protocol DCOM`), then fall back to WMI/DCOM with `Get-WmiObject`. Ping uses `Test-Connection` first and falls back to `Win32_PingStatus` through WMI.
