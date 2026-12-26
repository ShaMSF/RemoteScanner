# RemoteScanner To Do

- [x] Convert VBS file existence checks to PowerShell (`fileexists`, `folderexists`) with `path` parameters.
- [x] Convert registry value checks (`registrykeyvalue`) with `key`, `value`, `keytype`, and `expected` parameters; REG_SZ report/compare tested.
- [x] Convert process running checks (`processrunning`, `processrunningerror`) with `process` parameters.
- [x] Convert service state/start-mode checks (`servicestate`, `servicestartmode`, `servicestartmodeerror`) with `service`, `state`, and `startmode` parameters.
- [x] Download Sysinternals PsExec into `tools/PsExec` and add a basic `psexec` check (`command`, optional `arguments`, `timeout`). The downloaded executable reports v2.43; remote `hostname` returned exit code 0.
- [x] Rewrite the first HTA/VBS check batch: file-version, process-kill by name/ID, service start/stop/start-mode, and registry set/delete for REG_SZ, REG_DWORD, and REG_BINARY. Real tests are in `tests/FileVersionCheckTest.ps1`, `ProcessKillCheckTest.ps1`, `ServiceActionCheckTest.ps1`, `RegistryWriteCheckTest.ps1`, `RegistryAdvancedWriteCheckTest.ps1`, and `NewChecksDispatcherTest.ps1`.
- [ ] Consider JSON instead of XML for config/data. Current audit: 10 PowerShell files and 57 XML DOM/XPath call sites use XML; multi-step parameters already use JSON. Keep XML for now; JSON config only is the next option.
- [x] Implement configurable host scan concurrency. **Preferences → Concurrency...** defaults to 1; values greater than 1 process up to that many hosts per batch using worker jobs and temporary XML copies.
- [x] Rewrite the HTA/VBS environment-variable and share existence checks, including old `name` parameters and real success/failure tests in `tests/EnvironmentShareChecksTest.ps1`.
- [x] File/folder copy/delete/create checks: copies use local project/absolute/UNC sources and local-or-UNC destinations; delete/create remain target-path operations. Real local and UNC copy tests pass in `tests/FileOperationChecksTest.ps1` and `tests/FileOperationLocalCopyTest.ps1`.
- [x] Review registry checks: key/value existence and error variants, key creation with optional values, value set/delete, and key/value deletion. Full HKCU lifecycle passes in `tests/RegistryKeyChecksTest.ps1`.
- [ ] Re-review `RemoteScanner_Old\scan.hta` and `scanner.vbs` (not the intermediate Python implementation) for more reusable checks. File/folder operations and registry key/value lifecycle are done; next candidates: file contents, run/readstdout, and `xml_querynode`. SMS/AD-specific checks remain later.
