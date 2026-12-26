# RemoteScanner — PowerShell

A Windows remote PC management and troubleshooting tool, written from scratch in PowerShell. The initial version provides a WinForms GUI, an XML data file, and basic remote checks with a CLI twin for verification.

GitHub: https://github.com/ShaMSF/RemoteScanner

## Run

From this folder:

```bat
RemoteScanner.bat
```

or:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\RemoteScanner.ps1
```

The GUI has the same basic areas as the earlier Python version:

- **File / Scan / Preferences / Help** native menus
- **Start Scan / Stop Scan** controls and selected-check label
- A selectable computer summary grid
- A detail grid for the XML check events
- A status bar showing records and only the current data file name

Additional **File** menu commands for managing the computer table:

- **Open File...** — reads a text file containing hostnames separated by spaces, commas, semicolons, or line breaks and adds them to the table and data file.
- **Paste** — reads hostname text from the clipboard and adds those machines to the table.
- **Delete All** — asks for confirmation, then clears both the summary table and the XML data file.
- **Delete Selected** — asks for confirmation, then removes selected computers and their XML objects.
- **Unselect All** — clears every Selection checkbox without deleting any rows.
- **Delete Unselected** — removes rows whose **Selection** checkbox is clear, including machines that passed earlier checks, without a confirmation prompt, and removes their objects from the XML data file so they do not reappear later.
- **Copy Selected Hostname** — copies the selected computer names to the clipboard, one per line.
- **Copy All Hostname** — copies every hostname in the table to the clipboard, one per line.
- **Copy Selected Rows** — copies only selected summary rows as tab-separated text, including machine names and row details.
- **Copy All Rows** — copies every summary row as tab-separated text, including machine names and row details.

**Open Data File...** opens the full scanner XML data file: computer objects, check events, status/output, and saved selection states. **Open File...** opens a plain text hostname list and appends those machines to the current table. Passing a plain-text file to **Open Data File...** now produces a caught error message instead of an unhandled XML exception.

**Save** writes the current scanner XML data file. **Save As...** saves a copy and switches the current data file to the new path, including the current table and selection states.

Machines added through **Open Computer**, **Open File**, or **Paste** are automatically checked in the **Selection** column, so they are included in the next **Start Scan** without manual selection. Existing table rows and their selection statuses are left unchanged; only newly appended rows are selected.

Selection checkbox states are saved as `selected="true"` or `selected="false"` attributes on the XML computer objects when the GUI closes or selections are changed. Reopening the same data file restores those selection states.

Adding a machine that is already present shows an FYI prompt listing the duplicates. After a scan, `failurepoints = 0` automatically unselects a fully successful machine; nonzero failure points leave it selected for troubleshooting or retry.

The local `data\\RemoteScanner.xml` file is runtime data and is ignored by Git. Use **File → Open Data File...** to choose another XML data file; a fresh clone starts with an empty data file.

To scan:

1. Choose **Scan → Basic Remote Checks** and a check, or leave **All Basic Checks** selected.
2. Select computers in the **Selection** column (or use **File → Select All**).
3. Choose **Start Scan**.

## Initial checks

- **Ping** — uses `Test-Connection` first, with `Win32_PingStatus` through WMI/DCOM as fallback. When addresses are available, the result includes both **IPv4 and IPv6** troubleshooting strings instead of only the first DNS address.
- **CIM/WMI Connection** — tries PowerShell CIM over DCOM first, then WMI/DCOM.
- **Logged On User** — reads `Win32_ComputerSystem.UserName` and puts it in Notes 1, matching the original scanner convention.
- **Uptime / Last Boot Time** — reads `LastBootupTime`, calculates uptime, and puts the last-boot time and uptime in Notes 2 and Notes 3.
- **Computer and OS Information** — reads computer name, OS caption, version, and build information.
- **Disk Report** — reports fixed-disk free space and size through CIM/WMI.

Remote queries prefer current PowerShell CIM cmdlets using `New-CimSessionOption -Protocol DCOM`; `Get-WmiObject` remains as a fallback when a CIM session is not available.

## PsExec

PsExec binaries are **not uploaded to GitHub** because of the Sysinternals license. Download the current PsTools package from <https://download.sysinternals.com/files/PSTools.zip> and extract `PsExec64.exe` (and `PsExec.exe` if needed) into `tools\PsExec\`. That folder is ignored by Git; the note here is the tracked copy.

The basic `psexec` check uses `tools\PsExec\PsExec64.exe` first and falls back to `PsExec.exe`. The currently downloaded executable reports **PsExec v2.43**, even though the Sysinternals page may advertise a newer release.

## CLI verification

Run one check without the GUI:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\RemoteScanner.ps1 `
  -Computer <hostname> -Check ping -Cli -DataFile data\test.xml -Verbose
```

Run all basic checks:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\RemoteScanner.ps1 `
  -Computer <hostname> -Check all -Cli -DataFile data\RemoteScanner.xml -Verbose
```

The CLI writes the same XML events and summary variables as the GUI and prints computer, network status, IP troubleshooting information, status, success points, and failure points.

## Plug in new scan logic

- `config\basic.xml` defines named checks and their `type` values.
- `checks\BasicChecks.ps1` contains the check functions. Each returns a hashtable with `Result`, `Verification`, `Name`, `Comment`, and optional summary `Variables`.
- Add a function and a corresponding `<check name="..." type="..." />` entry to add new logic.
- `data\RemoteScanner.xml` uses the scanner-style `<object name="COMPUTER"><scan>...events...</scan><data>...</data></object>` structure, so result data remains reusable.

`tests\GuiHandlerTest.ps1` is a real GUI event-handler test: it loads the demo data, selects the row, invokes **Start Scan**, and prints the resulting summary.

`tests\FileMenuTest.ps1` checks the new File-menu commands: hostname parsing, adding machines, copying selected names, copying all row details, and deleting unselected rows.

`tests\InvertSelectionTest.ps1` verifies **Invert Selection** with an existing selection, with no selection, and with three newly selected machines.

`tests\SelectionPersistenceTest.ps1` verifies that selection checkbox states are saved to XML and restored after closing and reopening the GUI.

`tests\CopySelectedTest.ps1` verifies **Copy Selected Hostname** and **Copy Selected Rows** copy `Selection=True` rows and ignore highlighted-only rows.

`tests\CopyMultipleTest.ps1` verifies that multiple checked rows, including the last selected row, are all included in both copy operations.

`tests\CopySequenceTest.ps1` reproduces Delete All → add three machines → invert selection → check two rows → copy, verifying that both checked rows are included.

## Verification

The initial project was exercised on a Windows homelab host: the CLI and GUI Start Scan paths returned real ping, CIM/WMI, logged-on-user, uptime, computer-information, and disk results. The final all-checks run reported **6 success points and 0 failure points**. IP addresses and logged-on user names remain local result data, not repository content.

## Multi-step checks

Multi-step checks reuse named checks in order. Define reusable checks normally, then reference them by name:

```xml
<check name="Windows Health" type="multistep">
  <steps>
    <step ref="Ping" />
    <step ref="CIM/WMI Connection" />
    <step ref="File Exists - hosts" />
    <step ref="Windows Product Name" />
  </steps>
</check>
```

Each step can also define `type` and its parameters inline. Processing stops at the first failed step unless that step has `continueonerror="true"`. For GUI editing, the Parameters field accepts `steps=ref=Ping|ref=CIM/WMI Connection|ref=File Exists - hosts|ref=Windows Product Name`: use `|` between steps and `;` between attributes of one step, and avoid those characters inside values. Inline steps can use `type=fileexists;path=C:\Windows\System32\notepad.exe`. The editor also preserves child `<steps>` sections when other fields are edited.

The tracked `config/custom_checks.template.xml` includes a **Windows Health Multi-Step** example using reusable ping, authentication, file, and registry checks.

## Git workflow

Commits on this machine use a post-commit hook that runs `git push -u origin HEAD` automatically. After each commit, confirm `git status -sb` shows no ahead/behind count and use a fresh `git ls-remote origin refs/heads/main` to verify the remote SHA.
