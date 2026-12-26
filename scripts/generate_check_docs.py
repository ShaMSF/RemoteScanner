#!/usr/bin/env python3
"""Generate one Markdown document per RemoteScanner check/node.

The inventory comes from the actual PowerShell dispatcher and the legacy VBS
 dispatcher, not from a hand-maintained list. Existing XML examples are reused
when available; deferred nodes remain explicitly marked as deferred.
"""
from pathlib import Path
import html
import json
import re
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "checks"
OUT.mkdir(parents=True, exist_ok=True)

CURRENT_PATH = ROOT / "checks" / "BasicChecks.ps1"
OLD_VBS = ROOT.parent / "RemoteScanner_Old" / "scanner.vbs"
current_text = CURRENT_PATH.read_text(encoding="utf-8-sig", errors="replace")
current_types = set(re.findall(r"^\s*'([^']+)'\s*\{", current_text, re.M))
# These are orchestration nodes handled by RemoteScanner.ps1 rather than the
# BasicChecks dispatcher.
current_types.update({"all", "multistep"})

old_lines = OLD_VBS.read_text(encoding="utf-8-sig", errors="replace").splitlines()
legacy_lines = {}
for line_number, line in enumerate(old_lines[140:490], 141):
    match = re.search(r'Case\s+"([^"]+)"', line, re.I)
    if match:
        legacy_lines.setdefault(match.group(1).lower(), []).append(line_number)
legacy_types = set(legacy_lines)

# Descriptions from the current basic config.
descriptions = {}
current_examples = {}
for config in [ROOT / "config" / "basic.xml"]:
    if not config.exists():
        continue
    try:
        root = ET.parse(config).getroot()
        for check in root.iter("check"):
            node_type = (check.attrib.get("type") or "").lower()
            if not node_type:
                continue
            if check.attrib.get("description"):
                descriptions[node_type] = check.attrib["description"]
            current_examples.setdefault(node_type, []).append(dict(check.attrib))
    except ET.ParseError:
        pass

# Old configs use the node name as the XML element name. Collect real examples
# and the nearest non-empty ancestor description where one exists.
legacy_examples = {}
all_types = current_types | legacy_types
for config in (ROOT.parent / "RemoteScanner_Old" / "config").glob("*.xml"):
    try:
        root = ET.parse(config).getroot()
    except (ET.ParseError, OSError):
        continue
    parents = {child: parent for parent in root.iter() for child in parent}
    for element in root.iter():
        tag = element.tag.split("}")[-1].lower()
        if tag not in all_types:
            continue
        attrs = dict(element.attrib)
        legacy_examples.setdefault(tag, []).append({"tag": element.tag, "attrs": attrs})
        parent = parents.get(element)
        while parent is not None:
            text = (parent.attrib.get("description") or "").strip()
            if text and text.lower() not in {"giddy up", ""}:
                descriptions.setdefault(tag, text)
                break
            parent = parents.get(parent)

DESCRIPTIONS = {
    "all": "Runs the basic scan pipeline: ping, WMI authentication, computer information, logged-on user, uptime, and disk report.",
    "multistep": "Runs an ordered list of checks and stops at the first failure unless a step allows continuing.",
    "ping": "Tests whether the target computer responds to network ping, with a WMI ping fallback.",
    "wmi": "Opens a remote CIM/DCOM or WMI/DCOM session to verify WMI authentication.",
    "loggedonuser": "Reads the logged-on user from Win32_ComputerSystem.",
    "uptime": "Reads the last boot time and calculates computer uptime.",
    "computerinfo": "Reads computer name, operating-system caption, version, and build information.",
    "disks": "Reports fixed-disk free space and size using Win32_LogicalDisk.",
    "fileexists": "Checks whether a file exists at the specified path.",
    "folderexists": "Checks whether a folder exists at the specified path.",
    "remotefileexists": "Checks for a file on a remote target using the remote-file path rules.",
    "remotefolderexists": "Checks for a folder on a remote target using the remote-folder path rules.",
    "psexec": "Runs a command through Sysinternals PsExec and checks its exit code.",
    "servicestart": "Starts a Windows service.",
    "servicestop": "Stops a Windows service.",
    "servicesetstartmode": "Sets a Windows service start mode.",
    "servicestate": "Checks whether a Windows service is in the expected state.",
    "servicestartmode": "Checks a Windows service start mode.",
    "servicestartmodeerror": "Inverted service start-mode error check.",
    "processkill": "Kills a process by name or process ID.",
    "processrunning": "Checks whether a process is running.",
    "processrunningerror": "Inverted process-running error check.",
    "registrykeyvalueset": "Creates or updates a registry value.",
    "registrykeydeletevalue": "Deletes a registry value.",
    "registrykeyvalue": "Reads and compares a registry value.",
    "registrykeyexists": "Checks whether a registry key exists.",
    "registrykeyset": "Creates a registry key and optional values.",
    "registrykeydelete": "Deletes a registry key.",
    "registrykeyvalueexists": "Checks whether a registry value exists.",
    "registrykeyexistserror": "Inverted registry-key existence error check.",
    "copyfile": "Copies a local project/absolute/UNC file to a local or UNC destination.",
    "copyfolder": "Copies a local project/absolute/UNC folder beneath an existing destination folder.",
    "deletefile": "Deletes a file at the target path.",
    "deletefolder": "Deletes a folder at the target path.",
    "createfolder": "Creates a folder at the target path.",
    "environmentvariableexists": "Checks whether an environment variable exists and returns its value.",
    "shareexists": "Checks whether a Windows share exists.",
    "fileversion": "Reads and compares a file version.",
    "filecontainsstring": "Searches file contents case-insensitively for a string.",
    "filecontainserrorstring": "Inverted case-insensitive file-content error search.",
    "filereadline": "Finds and returns a case-sensitive matching line from a file.",
    "filecontainsstringinlastlines": "Searches only the last N lines of a file.",
    "filecontainsstringinlastlineserror": "Inverted last-lines file-content error search.",
    "run": "Runs a local command in the target session and checks its exit code.",
    "readstdout": "Runs a command, captures stdout, and searches it case-insensitively.",
    "xml_querynode": "Evaluates an XML XPath query and selects the true or false action from the node count.",
    "filesize": "Reports a file size in rounded KB, optionally comparing an expected size.",
    "foldersize": "Reports the rounded total size of files beneath a folder in MB.",
    "filedatecreated": "Reports or compares a file creation date.",
    "filedatemodified": "Reports or compares a file modification date.",
    "environmentvariablevalue": "Reads or compares an environment-variable value.",
    "environmentvariablevaluecontains": "Checks whether an environment-variable value contains a substring.",
    "registrykeyvalueerror": "Compares a registry value and reports the actual value on match/mismatch.",
    "registrykeymulticontains": "Checks a REG_MULTI_SZ value for a case-insensitive entry.",
    "scheduledtaskexists": "Checks for a scheduled task using Win32_ScheduledJob and Task Scheduler.",
    "eventlogerrorcount": "Counts Error events in a Windows log over a time window; defaults to 24 hours.",
    "freediskspace": "Checks fixed-disk free space against a minimum MB threshold.",
    "drivesize": "Reports fixed-disk size in rounded MB.",
    "logicaldeviceerror": "Checks CIM logical devices for an Error status.",
    "reboot": "Reboots the target; force=true uses the forced-reboot flag.",
    "shutdown": "Shuts down the target; force=true uses the forced-shutdown flag.",
    "sleep": "Waits for the specified number of seconds.",
    "quit": "Writes the final All Done event and requests that the scanner stop.",
    "appendtexttolocalfile": "Appends text to a local or UNC file unless the text is already present, using case-insensitive duplicate detection.",
    "oldfiles": "Reports files in a folder whose last-modified age exceeds maxage days, returning one event per file.",
    "deleteoldfiles": "Deletes files in a folder whose last-modified age exceeds maxage days and returns one event per file; recent files are left untouched.",
    "fileshowstringaftermatch": "Finds a case-insensitive text match in a file and returns the text after it, preserving the legacy 10S01 success filter and no-match behavior.",
    "logicalfilesecurity": "Checks a file's DACL for a matching domain/user ACE and access mask using Win32_LogicalFileSecuritySetting.",
    "logicalsharesecurity": "Checks a share's DACL for a matching domain/user ACE and access mask using Win32_LogicalShareSecuritySetting.",
    "getcomputername": "Retrieves the target computer's caption/name from Win32_ComputerSystem and returns it as a successful check event.",
    "createprocess": "Creates a hidden process on the target computer and returns the new process ID on success.",
    "connecttowmi": "Tests CIM/WMI connectivity to the target and reports integrated authentication on success.",
    "pingcomputer": "Pings the target and reports On-line on success or Unreachable/Request Timed Out on failure.",
    "lastbootuptime": "Retrieves the target's last boot time from Win32_OperatingSystem and calculates the current uptime.",
    "domainrole": "Maps Win32_ComputerSystem DomainRole values to standalone/member workstation/server and domain-controller role names.",
    "macaddress": "Returns the service name and MAC address from Win32_NetworkAdapterConfiguration for an optional WQL query.",
    "verifydnstocomputername": "Compares the CIM computer name with the target computer name and reports DNS Error on mismatch.",
    "dhcpsettings": "Returns adapter service name, DHCP enabled state, and DHCP server values from Win32_NetworkAdapterConfiguration for an optional WQL query.",
    "getdnsserversearchorder": "Returns adapter service name and DNS server search-order values from Win32_NetworkAdapterConfiguration for an optional WQL query.",
    "ipsubnet": "Finds an IP-enabled adapter address and calculates its network address by bitwise-ANDing the IPv4 address with the adapter subnet mask.",
    "wmiobjectsdatahealth": "Checks the WMI repository objects.data file age, with an optional path override for fresh and missing-file tests.",
    "win32_ntlogevent": "PowerShell Get-WinEvent adaptation: returns success events for System entries matching an event code and days-ago window, with ISO timestamps; no matches emit no event.",
    "failedsystemapplications": "Enumerates SMS system execution-history registry keys and reports each Failure state plus the failed-program count; an optional registry path supports fixtures.",
    "desktopiconexists": "Checks for a filename on the logged-on user's desktop, using the legacy Documents and Settings path or an optional modern desktop-path override.",
    "timezonecorrect": "Maps the second computer-name character to an Australian timezone and compares the current offset with the legacy expected value; overrides support testing.",
}

EXAMPLES = {
    "fileexists": 'path="C:\\Temp\\example.txt"',
    "folderexists": 'path="C:\\Temp\\examplefolder"',
    "remotefileexists": 'path="\\\\server\\share\\example.txt"',
    "remotefolderexists": 'path="\\\\server\\share\\examplefolder"',
    "registrykeyvalue": 'keypath="HKCU:\\Software\\Example" value="ExampleValue" keytype="REG_SZ" expected="expected-text"',
    "registrykeyvalueset": 'keypath="HKCU:\\Software\\Example" value="ExampleValue" keytype="REG_SZ" keyvalue="example"',
    "registrykeyexists": 'keypath="HKCU:\\Software\\Example"',
    "registrykeyset": 'keypath="HKCU:\\Software\\Example"',
    "registrykeydelete": 'keypath="HKCU:\\Software\\Example"',
    "registrykeyvalueexists": 'keypath="HKCU:\\Software\\Example" value="ExampleValue"',
    "registrykeyexistserror": 'keypath="HKCU:\\Software\\Example"',
    "copyfile": 'name=".\\scripts\\example.txt" destination="\\\\server\\C$\\Temp\\example.txt"',
    "copyfolder": 'source=".\\scripts\\examplefolder" destination="\\\\server\\C$\\Temp"',
    "deletefile": 'filename="C:\\Temp\\example.txt"',
    "deletefolder": 'foldername="C:\\Temp\\examplefolder"',
    "createfolder": 'foldername="C:\\Temp\\examplefolder"',
    "environmentvariableexists": 'name="COMPUTERNAME"',
    "shareexists": 'name="C$"',
    "filecontainsstring": 'filename="C:\\Temp\\example.txt" searchstring="needle"',
    "filecontainserrorstring": 'filename="C:\\Temp\\example.txt" searchstring="error"',
    "filereadline": 'filename="C:\\Temp\\example.txt" searchstring="exact-line"',
    "filecontainsstringinlastlines": 'filename="C:\\Temp\\example.txt" searchstring="needle" lastlines="10"',
    "filecontainsstringinlastlineserror": 'filename="C:\\Temp\\example.txt" searchstring="needle" lastlines="10"',
    "run": 'cmd="echo hello" wait="true"',
    "readstdout": 'name="echo hello" searchstring="hello" msgsuccess="found" msgfailure="not found"',
    "xml_querynode": 'query="/scanner/groups/group/check" trueaction="ping" falseaction="wmi"',
    "filesize": 'name="C:\\Temp\\example.bin" size="1024"',
    "foldersize": 'name="C:\\Temp\\examplefolder"',
    "filedatecreated": 'name="C:\\Temp\\example.txt" datecreated="2026-01-01T00:00:00Z"',
    "filedatemodified": 'name="C:\\Temp\\example.txt" datemodified="2026-01-01T00:00:00Z"',
    "environmentvariablevalue": 'name="COMPUTERNAME" envvalue="expected-value"',
    "environmentvariablevaluecontains": 'name="COMPUTERNAME" substring="POI"',
    "registrykeyvalueerror": 'name="HKCU:\\Software\\Example\\Value" keytype="REG_SZ" keyvalue="expected" errorifkeydoesnotexist="true"',
    "registrykeymulticontains": 'name="HKCU:\\Software\\Example\\MultiValue" keyvalue="expected-entry"',
    "scheduledtaskexists": 'name="Example Task"',
    "eventlogerrorcount": 'logfile="Application" hours="24"',
    "freediskspace": 'driveletter="C:" minimumsize="1000"',
    "drivesize": 'driveletter="C:"',
    "reboot": 'force="false" dryrun="true"',
    "shutdown": 'force="false" dryrun="true"',
    "sleep": 'time="5"',
    "quit": '',
    "multistep": 'steps="ping|wmi|registrykeyexists|fileexists|servicestate"',
    "appendtexttolocalfile": 'filename="C:\\Temp\\hosts.txt" text="10.0.0.1 example-host"',
    "oldfiles": 'path="C:\\Temp\\folder" maxage="30"',
    "deleteoldfiles": 'path="C:\\Temp\\folder" maxage="30"',
    "fileshowstringaftermatch": 'filename="C:\\Temp\\example.log" searchstring="needle"',
    "logicalfilesecurity": 'filename="C:\\Temp\\example.txt" domain="CONTOSO" username="ExampleUser" mask="2032127"',
    "logicalsharesecurity": 'sharename="C$" domain="CONTOSO" username="ExampleUser" mask="2032127"',
    "createprocess": 'command="cmd.exe /c echo hello"',
    "macaddress": 'query="where IPEnabled=true"',
    "dhcpsettings": 'query="where IPEnabled=true"',
    "getdnsserversearchorder": 'query="where IPEnabled=true"',
    "ipsubnet": 'ipaddress="192.168.1.10"',
    "wmiobjectsdatahealth": 'path="C:\\Windows\\system32\\wbem\\repository\\OBJECTS.DATA"',
    "win32_ntlogevent": 'eventcode="7036" daysago="1"',
    "failedsystemapplications": 'registrypath="HKCU:\\RemoteScannerTests\\FailedSystemApplications"',
    "desktopiconexists": 'filename="icon.txt" desktoppath="C:/Temp/Desktop"',
    "timezonecorrect": 'computername="A2-PC" timezoneoffset="600"',
}


def esc(value):
    return html.escape(str(value), quote=True)


def safe_name(node_type):
    value = re.sub(r"[^A-Za-z0-9_.-]+", "_", node_type).strip("._") or "node"
    return value.lower() + ".md"


def legacy_description(node_type):
    if node_type in DESCRIPTIONS:
        return DESCRIPTIONS[node_type]
    if node_type.startswith("sms") or node_type.startswith("ad_") or node_type in {
        "adsite", "computerismemberofglobalgroup", "ingroup", "lookupgroupmembership",
        "logicalfilesecurity", "logicalsharesecurity", "resourcedomain", "domainrole",
    }:
        return "Legacy SMS/AD-specific node; it remains deferred with the SMS/AD work."
    if node_type in {"reboot", "shutdown", "sleep", "quit"}:
        return DESCRIPTIONS[node_type]
    return "Legacy VBS check/node; its exact behavior is defined by the cited scanner.vbs dispatcher and reusable function."


def make_example(node_type, is_current):
    # Current PowerShell nodes get a current <check> example or a parameter
    # map example. Legacy element examples are only for deferred VBS nodes.
    examples = current_examples.get(node_type) or ([] if is_current else legacy_examples.get(node_type) or [])
    if examples:
        example = examples[0]
        if "tag" in example:
            attrs = " ".join(f'{key}="{esc(value)}"' for key, value in example["attrs"].items())
            return f"<{example['tag']}{(' ' + attrs) if attrs else ''} />"
        attrs = " ".join(f'{key}="{esc(value)}"' for key, value in example.items())
        return f"<check {attrs} />"
    if is_current and node_type not in EXAMPLES:
        return f'<check name="Example {node_type}" type="{esc(node_type)}" />'
    extra = EXAMPLES.get(node_type, 'name="Example"')
    if is_current:
        return f'<check name="Example {node_type}" type="{esc(node_type)}" {extra} />'
    return f'<{esc(node_type)} {extra} />'


nodes_path = OUT / "nodes.json"
existing_audit = {}
if nodes_path.exists():
    try:
        previous = json.loads(nodes_path.read_text(encoding="utf-8"))
        for previous_node in previous.get("nodes", []):
            if previous_node.get("current") and previous_node.get("audit") not in (None, "", "pending"):
                existing_audit[previous_node["type"]] = previous_node["audit"]
    except (ValueError, OSError, KeyError, TypeError):
        existing_audit = {}

nodes = []
for node_type in sorted(current_types | legacy_types):
    is_current = node_type in current_types
    is_legacy = node_type in legacy_types
    if is_current:
        status = "PowerShell implemented" if node_type not in {"all", "multistep"} else "PowerShell orchestration implemented"
    elif node_type.startswith("sms") or node_type.startswith("ad_"):
        status = "Deferred with SMS/AD"
    else:
        status = "Deferred legacy VBS node"
    description = DESCRIPTIONS.get(node_type) or descriptions.get(node_type) or legacy_description(node_type)
    filename = safe_name(node_type)
    nodes.append({
        "type": node_type,
        "file": filename,
        "current": is_current,
        "legacy": is_legacy,
        "status": status,
        "description": description,
        "example": make_example(node_type, is_current),
        "legacy_lines": legacy_lines.get(node_type, []),
        "audit": existing_audit.get(node_type, "pending"),
    })

(OUT / "nodes.json").write_text(json.dumps({"nodes": nodes}, indent=2, ensure_ascii=False), encoding="utf-8")
for node in nodes:
    source = []
    if node["legacy_lines"]:
        source.append("RemoteScanner_Old\\scanner.vbs dispatcher line(s): " + ", ".join(map(str, node["legacy_lines"])))
    if node["current"]:
        source.append("PowerShell dispatcher: checks\\BasicChecks.ps1")
    if not source:
        source.append("Legacy XML/config node")
    audit_text = "Audit pending; see tests/NodeAuditTest.ps1 and the index after the audit run."
    if node["current"] and node.get("audit") not in (None, "", "pending"):
        audit_text = str(node["audit"]) + "; see docs/checks/audit.md and docs/checks/multistep-audit.md."
    if not node["current"]:
        audit_text = "Not audited in the PowerShell batch; this node remains deferred."
    document = f"""# {node['type']}

**Status:** {node['status']}

## Description

{node['description']}

## What it does

{node['description']}

## Example

```xml
{node['example']}
```

## Success and failure

{audit_text}

## Source

{chr(10).join('- ' + item for item in source)}
"""
    (OUT / node["file"]).write_text(document, encoding="utf-8")

implemented = [n for n in nodes if n["current"]]
deferred = [n for n in nodes if not n["current"]]
index = ["# RemoteScanner check/node documentation", "",
         f"Generated from the PowerShell dispatcher and `RemoteScanner_Old\\scanner.vbs`.",
         "", f"**{len(implemented)} PowerShell/orchestration nodes; {len(deferred)} deferred legacy nodes.**",
         "", "Each document contains a description, behavior, an XML example, source references, and audit status.",
         "", "## PowerShell and orchestration nodes", "",
         "| Node | Status | Document |", "|---|---|---|"]
for node in implemented:
    index.append(f"| `{node['type']}` | {node['status']} | [`{node['file']}`]({node['file']}) |")
index += ["", "## Deferred legacy nodes", "", "| Node | Status | Document |", "|---|---|---|"]
for node in deferred:
    index.append(f"| `{node['type']}` | {node['status']} | [`{node['file']}`]({node['file']}) |")
index += ["", "## Audit", "", "Run `powershell -NoProfile -ExecutionPolicy Bypass -File ./tests/NodeAuditTest.ps1` from the project root. See [audit.md](audit.md) for the 61 reusable-node pairs and [multistep-audit.md](multistep-audit.md) for `all` and `multistep` orchestration results.", ""]
(OUT / "index.md").write_text("\n".join(index), encoding="utf-8")
print(f"Generated {len(nodes)} node documents: {len(implemented)} current, {len(deferred)} deferred")
