# RemoteScanner To Do

- [x] Convert VBS file existence checks to PowerShell (`fileexists`, `folderexists`) with `path` parameters.
- [x] Convert registry value checks (`registrykeyvalue`) with `key`, `value`, `keytype`, and `expected` parameters; REG_SZ report/compare tested.
- [x] Convert process running checks (`processrunning`, `processrunningerror`) with `process` parameters.
- [x] Convert service state/start-mode checks (`servicestate`, `servicestartmode`, `servicestartmodeerror`) with `service`, `state`, and `startmode` parameters.
- [x] Download Sysinternals PsExec into `tools/PsExec` and add a basic `psexec` check (`command`, optional `arguments`, `timeout`). The downloaded executable reports v2.43; remote `hostname` returned exit code 0.
- [ ] Add file-version, process-kill, service-start/stop, and advanced registry-type checks.
- [x] Implement configurable host scan concurrency. **Preferences → Concurrency...** defaults to 1; values greater than 1 process up to that many hosts per batch using worker jobs and temporary XML copies.
