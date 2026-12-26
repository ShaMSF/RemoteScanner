# Multi-step node audit

Real `Invoke-ScanChecks` executions; each scenario verifies event count and result order.

## deterministic-ping-auth-registry-file-service

| Step result | Verification | Comment |
|---|---|---|
| success | pingcomputer | IPv4: 192.168.88.1, 192.168.26.1, 192.168.8.142, 172.18.16.1; IPv6: fe80::3159:40d:efda:8eed, fe80::1790:376:1402:bfda, fe80::d091:6c11:1b67:4711, fe80::4912:9d31:5a86:3748 |
| success | connecttowmi | Integrated authentication |
| success | registrykeyexists | Registry key exists |
| success | fileexists | Exists |
| success | servicestate | State: Running Start mode: Manual |

**Pass: True**

## random-success-order

| Step result | Verification | Comment |
|---|---|---|
| success | servicestate | State: Running Start mode: Manual |
| success | fileexists | Exists |
| success | connecttowmi | Integrated authentication |
| success | registrykeyexists | Registry key exists |
| success | pingcomputer | IPv4: 192.168.88.1, 192.168.26.1, 192.168.8.142, 172.18.16.1; IPv6: fe80::3159:40d:efda:8eed, fe80::1790:376:1402:bfda, fe80::d091:6c11:1b67:4711, fe80::4912:9d31:5a86:3748 |

**Pass: True**

## random-stop-on-file-failure

| Step result | Verification | Comment |
|---|---|---|
| success | fileexists | Exists |
| success | pingcomputer | IPv4: 192.168.88.1, 192.168.26.1, 192.168.8.142, 172.18.16.1; IPv6: fe80::3159:40d:efda:8eed, fe80::1790:376:1402:bfda, fe80::d091:6c11:1b67:4711, fe80::4912:9d31:5a86:3748 |
| success | registrykeyexists | Registry key exists |
| success | connecttowmi | Integrated authentication |
| success | servicestate | State: Running Start mode: Manual |
| failure | fileexists | Does not exist or could not be queried |

**Pass: True**

## all-local-pipeline

| Step result | Verification | Comment |
|---|---|---|
| success | pingcomputer | IPv4: 192.168.88.1, 192.168.26.1, 192.168.8.142, 172.18.16.1; IPv6: fe80::3159:40d:efda:8eed, fe80::1790:376:1402:bfda, fe80::d091:6c11:1b67:4711, fe80::4912:9d31:5a86:3748 |
| success | connecttowmi | Integrated authentication |
| success | drivesize | C: Free=403225 MB Size=1999068 MB; D: Free=1044408 MB Size=2000382 MB |
| success | computerinfo | POI-PC   Microsoft Windows 11 Pro   Version 10.0.26300 Build 26300 |
| success | loggedonuser | Poi-PC\Poi |
| success | lastbootuptime | Uptime: 1 days, 15:03:18 |

**Pass: True**

## all-invalid-host-stop

| Step result | Verification | Comment |
|---|---|---|
| failure | pingcomputer | Unreachable |

**Pass: True**

