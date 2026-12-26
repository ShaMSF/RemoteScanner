# RemoteScanner check/node documentation

Generated from the PowerShell dispatcher and `RemoteScanner_Old\scanner.vbs`.

**63 PowerShell/orchestration nodes; 80 deferred legacy nodes.**

Each document contains a description, behavior, an XML example, source references, and audit status.

## PowerShell and orchestration nodes

| Node | Status | Document |
|---|---|---|
| `all` | PowerShell orchestration implemented | [`all.md`](all.md) |
| `computerinfo` | PowerShell implemented | [`computerinfo.md`](computerinfo.md) |
| `copyfile` | PowerShell implemented | [`copyfile.md`](copyfile.md) |
| `copyfolder` | PowerShell implemented | [`copyfolder.md`](copyfolder.md) |
| `createfolder` | PowerShell implemented | [`createfolder.md`](createfolder.md) |
| `deletefile` | PowerShell implemented | [`deletefile.md`](deletefile.md) |
| `deletefolder` | PowerShell implemented | [`deletefolder.md`](deletefolder.md) |
| `disks` | PowerShell implemented | [`disks.md`](disks.md) |
| `drivesize` | PowerShell implemented | [`drivesize.md`](drivesize.md) |
| `environmentvariableexists` | PowerShell implemented | [`environmentvariableexists.md`](environmentvariableexists.md) |
| `environmentvariablevalue` | PowerShell implemented | [`environmentvariablevalue.md`](environmentvariablevalue.md) |
| `environmentvariablevaluecontains` | PowerShell implemented | [`environmentvariablevaluecontains.md`](environmentvariablevaluecontains.md) |
| `eventlogerrorcount` | PowerShell implemented | [`eventlogerrorcount.md`](eventlogerrorcount.md) |
| `filecontainserrorstring` | PowerShell implemented | [`filecontainserrorstring.md`](filecontainserrorstring.md) |
| `filecontainsstring` | PowerShell implemented | [`filecontainsstring.md`](filecontainsstring.md) |
| `filecontainsstringinlastlines` | PowerShell implemented | [`filecontainsstringinlastlines.md`](filecontainsstringinlastlines.md) |
| `filecontainsstringinlastlineserror` | PowerShell implemented | [`filecontainsstringinlastlineserror.md`](filecontainsstringinlastlineserror.md) |
| `filedatecreated` | PowerShell implemented | [`filedatecreated.md`](filedatecreated.md) |
| `filedatemodified` | PowerShell implemented | [`filedatemodified.md`](filedatemodified.md) |
| `fileexists` | PowerShell implemented | [`fileexists.md`](fileexists.md) |
| `filereadline` | PowerShell implemented | [`filereadline.md`](filereadline.md) |
| `filesize` | PowerShell implemented | [`filesize.md`](filesize.md) |
| `fileversion` | PowerShell implemented | [`fileversion.md`](fileversion.md) |
| `folderexists` | PowerShell implemented | [`folderexists.md`](folderexists.md) |
| `foldersize` | PowerShell implemented | [`foldersize.md`](foldersize.md) |
| `freediskspace` | PowerShell implemented | [`freediskspace.md`](freediskspace.md) |
| `loggedonuser` | PowerShell implemented | [`loggedonuser.md`](loggedonuser.md) |
| `logicaldeviceerror` | PowerShell implemented | [`logicaldeviceerror.md`](logicaldeviceerror.md) |
| `multistep` | PowerShell orchestration implemented | [`multistep.md`](multistep.md) |
| `ping` | PowerShell implemented | [`ping.md`](ping.md) |
| `processkill` | PowerShell implemented | [`processkill.md`](processkill.md) |
| `processrunning` | PowerShell implemented | [`processrunning.md`](processrunning.md) |
| `processrunningerror` | PowerShell implemented | [`processrunningerror.md`](processrunningerror.md) |
| `psexec` | PowerShell implemented | [`psexec.md`](psexec.md) |
| `quit` | PowerShell implemented | [`quit.md`](quit.md) |
| `readstdout` | PowerShell implemented | [`readstdout.md`](readstdout.md) |
| `reboot` | PowerShell implemented | [`reboot.md`](reboot.md) |
| `registrykeydelete` | PowerShell implemented | [`registrykeydelete.md`](registrykeydelete.md) |
| `registrykeydeletevalue` | PowerShell implemented | [`registrykeydeletevalue.md`](registrykeydeletevalue.md) |
| `registrykeyexists` | PowerShell implemented | [`registrykeyexists.md`](registrykeyexists.md) |
| `registrykeyexistserror` | PowerShell implemented | [`registrykeyexistserror.md`](registrykeyexistserror.md) |
| `registrykeymulticontains` | PowerShell implemented | [`registrykeymulticontains.md`](registrykeymulticontains.md) |
| `registrykeyset` | PowerShell implemented | [`registrykeyset.md`](registrykeyset.md) |
| `registrykeyvalue` | PowerShell implemented | [`registrykeyvalue.md`](registrykeyvalue.md) |
| `registrykeyvalueerror` | PowerShell implemented | [`registrykeyvalueerror.md`](registrykeyvalueerror.md) |
| `registrykeyvalueexists` | PowerShell implemented | [`registrykeyvalueexists.md`](registrykeyvalueexists.md) |
| `registrykeyvalueset` | PowerShell implemented | [`registrykeyvalueset.md`](registrykeyvalueset.md) |
| `remotefileexists` | PowerShell implemented | [`remotefileexists.md`](remotefileexists.md) |
| `remotefolderexists` | PowerShell implemented | [`remotefolderexists.md`](remotefolderexists.md) |
| `run` | PowerShell implemented | [`run.md`](run.md) |
| `scheduledtaskexists` | PowerShell implemented | [`scheduledtaskexists.md`](scheduledtaskexists.md) |
| `servicesetstartmode` | PowerShell implemented | [`servicesetstartmode.md`](servicesetstartmode.md) |
| `servicestart` | PowerShell implemented | [`servicestart.md`](servicestart.md) |
| `servicestartmode` | PowerShell implemented | [`servicestartmode.md`](servicestartmode.md) |
| `servicestartmodeerror` | PowerShell implemented | [`servicestartmodeerror.md`](servicestartmodeerror.md) |
| `servicestate` | PowerShell implemented | [`servicestate.md`](servicestate.md) |
| `servicestop` | PowerShell implemented | [`servicestop.md`](servicestop.md) |
| `shareexists` | PowerShell implemented | [`shareexists.md`](shareexists.md) |
| `shutdown` | PowerShell implemented | [`shutdown.md`](shutdown.md) |
| `sleep` | PowerShell implemented | [`sleep.md`](sleep.md) |
| `uptime` | PowerShell implemented | [`uptime.md`](uptime.md) |
| `wmi` | PowerShell implemented | [`wmi.md`](wmi.md) |
| `xml_querynode` | PowerShell implemented | [`xml_querynode.md`](xml_querynode.md) |

## Deferred legacy nodes

| Node | Status | Document |
|---|---|---|
| `ad_addglobalgrouptolocalgroupwithauth` | Deferred with SMS/AD | [`ad_addglobalgrouptolocalgroupwithauth.md`](ad_addglobalgrouptolocalgroupwithauth.md) |
| `ad_addusertoglobalgroup` | Deferred with SMS/AD | [`ad_addusertoglobalgroup.md`](ad_addusertoglobalgroup.md) |
| `ad_addworkstationtoglobalgroup` | Deferred with SMS/AD | [`ad_addworkstationtoglobalgroup.md`](ad_addworkstationtoglobalgroup.md) |
| `ad_computerpasswordage` | Deferred with SMS/AD | [`ad_computerpasswordage.md`](ad_computerpasswordage.md) |
| `ad_distinguishedname` | Deferred with SMS/AD | [`ad_distinguishedname.md`](ad_distinguishedname.md) |
| `ad_findduplicatecomputerinforest` | Deferred with SMS/AD | [`ad_findduplicatecomputerinforest.md`](ad_findduplicatecomputerinforest.md) |
| `ad_location` | Deferred with SMS/AD | [`ad_location.md`](ad_location.md) |
| `ad_removeworkstationfromglobalgroup` | Deferred with SMS/AD | [`ad_removeworkstationfromglobalgroup.md`](ad_removeworkstationfromglobalgroup.md) |
| `adsite` | Deferred legacy VBS node | [`adsite.md`](adsite.md) |
| `appenddnssuffixsearchorder` | Deferred legacy VBS node | [`appenddnssuffixsearchorder.md`](appenddnssuffixsearchorder.md) |
| `appendtexttolocalfile` | Deferred legacy VBS node | [`appendtexttolocalfile.md`](appendtexttolocalfile.md) |
| `assistinifile` | Deferred legacy VBS node | [`assistinifile.md`](assistinifile.md) |
| `bluetooth` | Deferred legacy VBS node | [`bluetooth.md`](bluetooth.md) |
| `computerismemberofglobalgroup` | Deferred legacy VBS node | [`computerismemberofglobalgroup.md`](computerismemberofglobalgroup.md) |
| `connecttowmi` | Deferred legacy VBS node | [`connecttowmi.md`](connecttowmi.md) |
| `createprocess` | Deferred legacy VBS node | [`createprocess.md`](createprocess.md) |
| `databaseconnection` | Deferred legacy VBS node | [`databaseconnection.md`](databaseconnection.md) |
| `deleteoldfiles` | Deferred legacy VBS node | [`deleteoldfiles.md`](deleteoldfiles.md) |
| `desktopiconexists` | Deferred legacy VBS node | [`desktopiconexists.md`](desktopiconexists.md) |
| `dhcpsettings` | Deferred legacy VBS node | [`dhcpsettings.md`](dhcpsettings.md) |
| `domainrole` | Deferred legacy VBS node | [`domainrole.md`](domainrole.md) |
| `executenodes` | Deferred legacy VBS node | [`executenodes.md`](executenodes.md) |
| `failedsystemapplications` | Deferred legacy VBS node | [`failedsystemapplications.md`](failedsystemapplications.md) |
| `fileshowstringaftermatch` | Deferred legacy VBS node | [`fileshowstringaftermatch.md`](fileshowstringaftermatch.md) |
| `getcomputername` | Deferred legacy VBS node | [`getcomputername.md`](getcomputername.md) |
| `getdnsserversearchorder` | Deferred legacy VBS node | [`getdnsserversearchorder.md`](getdnsserversearchorder.md) |
| `ingroup` | Deferred legacy VBS node | [`ingroup.md`](ingroup.md) |
| `ipsubnet` | Deferred legacy VBS node | [`ipsubnet.md`](ipsubnet.md) |
| `issms2003clientassigned` | Deferred legacy VBS node | [`issms2003clientassigned.md`](issms2003clientassigned.md) |
| `issms2003clientinstalled` | Deferred legacy VBS node | [`issms2003clientinstalled.md`](issms2003clientinstalled.md) |
| `lastbootuptime` | Deferred legacy VBS node | [`lastbootuptime.md`](lastbootuptime.md) |
| `logicalfilesecurity` | Deferred legacy VBS node | [`logicalfilesecurity.md`](logicalfilesecurity.md) |
| `logicalsharesecurity` | Deferred legacy VBS node | [`logicalsharesecurity.md`](logicalsharesecurity.md) |
| `lookupgroupmembership` | Deferred legacy VBS node | [`lookupgroupmembership.md`](lookupgroupmembership.md) |
| `macaddress` | Deferred legacy VBS node | [`macaddress.md`](macaddress.md) |
| `makeandmodel` | Deferred legacy VBS node | [`makeandmodel.md`](makeandmodel.md) |
| `nbtstat_verifyhostname` | Deferred legacy VBS node | [`nbtstat_verifyhostname.md`](nbtstat_verifyhostname.md) |
| `oldfiles` | Deferred legacy VBS node | [`oldfiles.md`](oldfiles.md) |
| `osd_cancelbuild` | Deferred legacy VBS node | [`osd_cancelbuild.md`](osd_cancelbuild.md) |
| `osd_schedulebuild` | Deferred legacy VBS node | [`osd_schedulebuild.md`](osd_schedulebuild.md) |
| `peerdp_error` | Deferred legacy VBS node | [`peerdp_error.md`](peerdp_error.md) |
| `peerdp_status` | Deferred legacy VBS node | [`peerdp_status.md`](peerdp_status.md) |
| `pingcomputer` | Deferred legacy VBS node | [`pingcomputer.md`](pingcomputer.md) |
| `prestagebdp` | Deferred legacy VBS node | [`prestagebdp.md`](prestagebdp.md) |
| `radia_enumeratepackages` | Deferred legacy VBS node | [`radia_enumeratepackages.md`](radia_enumeratepackages.md) |
| `resourcedomain` | Deferred legacy VBS node | [`resourcedomain.md`](resourcedomain.md) |
| `serialasset` | Deferred legacy VBS node | [`serialasset.md`](serialasset.md) |
| `setdatabasevalue` | Deferred legacy VBS node | [`setdatabasevalue.md`](setdatabasevalue.md) |
| `setdnsserversearchorder` | Deferred legacy VBS node | [`setdnsserversearchorder.md`](setdnsserversearchorder.md) |
| `setdnssuffixsearchorder` | Deferred legacy VBS node | [`setdnssuffixsearchorder.md`](setdnssuffixsearchorder.md) |
| `sms_addtocollection` | Deferred with SMS/AD | [`sms_addtocollection.md`](sms_addtocollection.md) |
| `sms_cacheinfo` | Deferred with SMS/AD | [`sms_cacheinfo.md`](sms_cacheinfo.md) |
| `sms_cacheinfo1` | Deferred with SMS/AD | [`sms_cacheinfo1.md`](sms_cacheinfo1.md) |
| `sms_ccm_ctm_jobstateex_error` | Deferred with SMS/AD | [`sms_ccm_ctm_jobstateex_error.md`](sms_ccm_ctm_jobstateex_error.md) |
| `sms_ccm_executionrequest_error` | Deferred with SMS/AD | [`sms_ccm_executionrequest_error.md`](sms_ccm_executionrequest_error.md) |
| `sms_ccm_softwaredistribution_exists` | Deferred with SMS/AD | [`sms_ccm_softwaredistribution_exists.md`](sms_ccm_softwaredistribution_exists.md) |
| `sms_dpfreespace` | Deferred with SMS/AD | [`sms_dpfreespace.md`](sms_dpfreespace.md) |
| `sms_lastadvertstatusmessage` | Deferred with SMS/AD | [`sms_lastadvertstatusmessage.md`](sms_lastadvertstatusmessage.md) |
| `sms_mpcert` | Deferred with SMS/AD | [`sms_mpcert.md`](sms_mpcert.md) |
| `sms_mplist` | Deferred with SMS/AD | [`sms_mplist.md`](sms_mplist.md) |
| `sms_mpproxyinformation` | Deferred with SMS/AD | [`sms_mpproxyinformation.md`](sms_mpproxyinformation.md) |
| `sms_policy` | Deferred with SMS/AD | [`sms_policy.md`](sms_policy.md) |
| `sms_policyretrieved` | Deferred with SMS/AD | [`sms_policyretrieved.md`](sms_policyretrieved.md) |
| `sms_removefromcollection` | Deferred with SMS/AD | [`sms_removefromcollection.md`](sms_removefromcollection.md) |
| `sms_repairclient` | Deferred with SMS/AD | [`sms_repairclient.md`](sms_repairclient.md) |
| `sms_rerunadvert` | Deferred with SMS/AD | [`sms_rerunadvert.md`](sms_rerunadvert.md) |
| `smsadvertisementstatusmessages` | Deferred with SMS/AD | [`smsadvertisementstatusmessages.md`](smsadvertisementstatusmessages.md) |
| `smsgenerateccr` | Deferred with SMS/AD | [`smsgenerateccr.md`](smsgenerateccr.md) |
| `smsgetassignedsite` | Deferred with SMS/AD | [`smsgetassignedsite.md`](smsgetassignedsite.md) |
| `smsguid` | Deferred with SMS/AD | [`smsguid.md`](smsguid.md) |
| `smspolicyretrieval` | Deferred with SMS/AD | [`smspolicyretrieval.md`](smspolicyretrieval.md) |
| `smsrequestmachinepolicy` | Deferred with SMS/AD | [`smsrequestmachinepolicy.md`](smsrequestmachinepolicy.md) |
| `smsresetpolicy` | Deferred with SMS/AD | [`smsresetpolicy.md`](smsresetpolicy.md) |
| `smssetassignedsite` | Deferred with SMS/AD | [`smssetassignedsite.md`](smssetassignedsite.md) |
| `smswmiquery` | Deferred with SMS/AD | [`smswmiquery.md`](smswmiquery.md) |
| `timezonecorrect` | Deferred legacy VBS node | [`timezonecorrect.md`](timezonecorrect.md) |
| `verifydnstocomputername` | Deferred legacy VBS node | [`verifydnstocomputername.md`](verifydnstocomputername.md) |
| `vpro` | Deferred legacy VBS node | [`vpro.md`](vpro.md) |
| `win32_ntlogevent` | Deferred legacy VBS node | [`win32_ntlogevent.md`](win32_ntlogevent.md) |
| `wmiobjectsdatahealth` | Deferred legacy VBS node | [`wmiobjectsdatahealth.md`](wmiobjectsdatahealth.md) |

## Audit

Run `powershell -NoProfile -ExecutionPolicy Bypass -File ./tests/NodeAuditTest.ps1` from the project root. See [audit.md](audit.md) for the 61 reusable-node pairs and [multistep-audit.md](multistep-audit.md) for `all` and `multistep` orchestration results.
