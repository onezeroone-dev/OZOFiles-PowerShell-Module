# Function consolidation, Phase 1: notes for the Phase 2 callers

OZOFiles 1.3.0 (2026-12-15, Pshelly). Six Windows-only functions gathered
from the OZO Lab and Windows scripts. Survey:
`~/Git/Orchestrator/claude/plans/orchestrator-function-consolidation-survey.md`.

All six raise `System.PlatformNotSupportedException` off Windows (checked
with `[Environment]::OSVersion.Platform`, since `$IsWindows` doesn't exist
in 5.1). Not run on Linux; tested only by mocking the private
`Test-OZOFilesWindows`. `RequiredModules` unchanged.

Path parameters are `-LiteralPath` (brackets literal), resolved against the
PowerShell location, not the process directory. Errors are terminating and
carry the original .NET exception (not `MethodInvocationException`), so a
typed `Catch` works, including inside a class method (verified 5.1 and 7).

## Per function

### Test-OZOZoneIdentifier

- **Sources:** Lab-Create-VMs and Lab-Customize-ISOs `TestDownloadMark`
  (identical).
- **Differences:** none. Pipeline input added (one Boolean per path).
- **Callers:** `[OzoISOBase]::TestDownloadMark($p)` becomes
  `(Test-OZOZoneIdentifier -LiteralPath $p)`.

### New-OZOAdminOnlyDirectorySecurity

- **Sources:** Lab-Customize-ISOs and Lab-Implement-Prerequisites
  `NewAdminOnlySecurity` (owner-setting, adopted); Installer-Customizer
  `OWICAcl.AdminOnlyDirectorySecurity` (no owner).
- **Difference for Installer-Customizer:** the object now names
  Administrators as owner. `Set-Acl` with it writes the owner too, which
  needs an elevated session (the script's real runs are elevated). Its unit
  test `Steps.Tests.ps1:165` checks only the rule SIDs, so it should still
  pass; if `Set-Acl` is mocked, nothing changes. Unelevated use fails with
  "This security ID may not be assigned as the owner".

### New-OZODirectoryWithSecurity

- **Sources:** Lab-Customize-ISOs and Lab-Implement-Prerequisites
  `NewDirectoryWithSecurity` (identical).
- **Differences:**
  - Returns the new `DirectoryInfo` (sources returned nothing): use
    `$null = New-OZODirectoryWithSecurity ...` in scripts.
  - Supports `-WhatIf`/`-Confirm` (`ConfirmImpact` Medium). Callers running
    under `-WhatIf` get no folder and no output.
  - "Exists" means any entry, including a dangling junction (sources used
    `Directory.Exists`/`File.Exists`, which miss a broken link). Exception
    is `IOException` "already exists" (sources threw a plain string, so a
    caller matching the message text must change; none found).
  - **New post-create check:** see the security notes. Raises
    `UnauthorizedAccessException` if the folder's explicit rules, protection
    or (when Security names one) owner don't match.
  - `HKCU:\`, other non-FileSystem paths and `\\?\`/`\\.\` paths raise
    `ArgumentException` (also written with forward slashes, `//?/`).
  - **After PaulBlart's review (same day):** the parent folder must exist,
    else `DirectoryNotFoundException` and nothing created (sources created
    missing parents silently). `-CreateParents` creates them one level at a
    time, each checked like the leaf. Every current call site creates in a
    folder that already exists (Customize-ISOs: staging in `Mount`;
    Prerequisites: staging next to the lab folder, `Mount` in staging or
    the lab folder, temp in `%TEMP%`), so none needs the switch.
  - Fails closed (`UnauthorizedAccessException`, nothing created) if the
    nearest existing parent or anything above it is a reparse point, and
    re-checks the leaf and all parents after creating. A lab folder on a
    volume mounted into a folder (a mount point) would now be refused.
  - When Security names no owner, the folder's owner must be
    Administrators, SYSTEM or the running account (as Prerequisites'
    `NewSecureDirectory` already checks).
- **Callers:** Prerequisites' `NewSecureDirectory` keeps its own
  "folder is empty" check, which this function doesn't do; its owner check
  now duplicates the function's (harmless).

### Test-OZOAdminOnlyAcl

- **Sources:** Lab-Customize-ISOs and Lab-Implement-Prerequisites
  `TestAdminOnlyAcl` (identical).
- **Differences:** parameter typed `FileSystemSecurity` (sources:
  `[Object]`); pipeline input. Same results. Added `-RequireAdminOwner`
  (opt-in, PaulBlart finding 6): also False unless Administrators or
  SYSTEM owns it.
- **Callers:** `[X]::TestAdminOnlyAcl((Get-Acl ...))` becomes
  `(Test-OZOAdminOnlyAcl -AclObject (Get-Acl ...))`.
- **Customize-ISOs, Phase 2 (PaulBlart finding 5, left for Phase 2):**
  make `TestMountFolder` also require
  `Get-Acl -LiteralPath $MountDir | Test-OZOAdminOnlyAcl -RequireAdminOwner`
  and no `Get-OZOReparsePoint -LiteralPath $MountDir -Ancestors` hit, and
  move `PrepareStaging` to `New-OZODirectoryWithSecurity` (which closes
  the owner gap there). Add the test PaulBlart names (admin-only DACL owned
  by a user SID makes `PrepareStaging` return False).

### Get-OZOAclWriter

- **Sources:** Lab-Customize-ISOs `GetWriterSids` (broad, adopted as the
  default); Installer-Customizer `OWICAcl.NonAdminWriters`.
- **Output:** objects (`OZOAclWriter`) with `Sid` and `Name`, not strings.
  `Name` is the translated account name (`BUILTIN\Users`), or the SID when
  it can't be translated.
- **Owner (PaulBlart finding 2, by default):** an owner that isn't
  Administrators or SYSTEM is now returned too, unless an OWNER RIGHTS
  entry applying to the item takes its implicit ChangePermissions away
  (then it counts only what OWNER RIGHTS Allow entries grant). Its implicit
  right counts only if `-Right` includes ChangePermissions.
- **Lab-Customize-ISOs:** `GetWriterSids($p)` becomes
  `@((Get-OZOAclWriter -LiteralPath $p).Sid)`. Results identical except
  that a non-admin owner now appears too (files owned by the operator
  report the operator, whom the caller already excludes). It still throws
  when the ACL can't be read.
- **Installer-Customizer** reproduces its current set with
  `Get-OZOAclWriter -AclObject $acl -IdentityFilter 'S-1-5-32-545','S-1-5-11','S-1-1-0','S-1-5-4' -ExcludeInheritOnly -Right 'WriteData, AppendData, ChangePermissions, TakeOwnership'`
  and uses `.Name`. If one of the four groups owns the item (rare), it is
  now reported too, its implicit right counting through ChangePermissions.
  Wording change: names become `BUILTIN\Users`,
  `NT AUTHORITY\Authenticated Users`, `Everyone`, `NT AUTHORITY\INTERACTIVE`
  (localised) instead of its fixed English labels. Without `-Right`, it
  would also warn for Delete, WriteAttributes, WriteExtendedAttributes,
  DeleteSubdirectoriesAndFiles and generic rights on the object itself;
  that's arguably more correct (WriteAttributes alone can turn an empty
  folder into a junction, pitfalls file) but changes when it warns: a
  decision for the human, hence `-Right` exists.
- **Added beyond the brief:** `-Right` (needed to reproduce
  Installer-Customizer exactly).

### Get-OZOReparsePoint

- **Sources:** WSD `Get-OZOReparsePoint` (item and parents); Lab-Customize-
  ISOs `TestReparsePoint` (item) and `FindReparsePoint` (first child);
  Lab-Create-VMs `GetLinkProblem`.
- **Shape:** default checks the item only; `-Ancestors` adds parents
  (nearest first, from the path text); `-Recurse` adds everything below,
  hidden and system included, never entering a reparse point. Output order:
  item, ancestors, descendants, each streamed as found.
- **WSD:** `Get-OZOReparsePoint -Path $p` becomes
  `Get-OZOReparsePoint -LiteralPath $p -Ancestors`. Differences: relative
  paths resolve against the PowerShell location (WSD used
  `GetFullPath`, the process directory); the parameter is `-LiteralPath`;
  WSD's own function of the same name must be removed or it shadows the
  module's.
- **Lab-Customize-ISOs:** `TestReparsePoint($p)` becomes
  `@(Get-OZOReparsePoint -LiteralPath $p).Count -gt 0`;
  `FindReparsePoint($p)` becomes
  `[String](Get-OZOReparsePoint -LiteralPath $p -Recurse | Select-Object -First 1)`,
  but note `-Recurse` also returns `$p` itself if it is a link (the source
  checked only children), so where the script checks the item separately
  first the combined call can replace both. Differences: the source's
  `Get-ChildItem -Recurse` would list items under a junction it can't enter
  (none, as it doesn't follow); this walks folder by folder and fails on
  any folder it can't list (source: same, via `-ErrorAction Stop`).
- **Lab-Create-VMs:** `GetLinkProblem($p)` becomes a `Try` around
  `Get-OZOReparsePoint -LiteralPath $p` with
  `Catch [System.IO.FileNotFoundException],[System.IO.DirectoryNotFoundException]`
  for "nothing there" and a general `Catch` for "can't be checked". The
  thrown exceptions are the original .NET ones, so the typed catch works
  from a class method (verified).

## Security-relevant points (for PaulBlart)

1. **Create race (New-OZODirectoryWithSecurity).** Verified on 5.1 and 7:
   `Directory.CreateDirectory(path, sec)` and
   `FileSystemAclExtensions.Create` both return an **existing** folder
   silently, without applying the ACL. So the sources' "throws if it
   exists, so nothing can race in between" left a window between the check
   and the create. The function now reads the ACL back and fails closed on
   any mismatch (explicit rules, protection, owner if named). Residual: an
   attacker who pre-creates the folder with an identical protected DACL is
   only caught when Security names an owner (admin-only always does).
2. **Parent folders** must exist unless `-CreateParents`, which creates and
   checks them one level at a time. Any reparse point among the parents
   (before) or the leaf and parents (after) fails closed. An existing
   parent that a non-admin owns or can delete in still lets that account
   swap the new folder later; documented, not checked (C:\ itself is
   owned by TrustedInstaller and Authenticated Users can create in it).
3. **Get-OZOReparsePoint fails closed** on any unreadable entry or folder;
   checks are point-in-time (an account with WriteAttributes can turn an
   empty folder into a junction later).
4. **Test-OZOZoneIdentifier fails open** (unreadable means False), as the
   sources did; both callers use it only to add a warning.
5. **Get-OZOAclWriter** reports Allow entries; Deny entries aren't
   subtracted. Name translation of domain SIDs may contact a domain
   controller (slow, not a write). Mask read unsigned so generic rights
   (GA, GW) count.
6. **Test-OZOAdminOnlyAcl** doesn't check the owner by default (as the
   sources); `-RequireAdminOwner` does. A protected empty DACL returns True.
7. Unelevated, any Security naming Administrators as owner fails atomically
   (nothing created), verified on 5.1 and 7.

## Tests

`Tests/Unit/`: `Test-OZOZoneIdentifier.Tests.ps1`, `AdminOnlyAcl.Tests.ps1`
(both admin-only functions), `New-OZODirectoryWithSecurity.Tests.ps1`,
`Get-OZOAclWriter.Tests.ps1`, `Get-OZOReparsePoint.Tests.ps1`; Module
tests extended (exports, parameters, static .NET inventory now includes
`FileSystemAclExtensions`). The new private wrapper
`New-OZOFilesDirectoryWithAcl` is guarded like the other .NET writers.
Junctions are made with `mklink /J` and removed non-recursively in
`AfterEach`. Mutants killed by Pshelly: rule comparison removed, owner not
compared, existence check skipped, recursion swallowing errors, ancestors
not walked, `-ExcludeInheritOnly` ignored.

## Phase 4 addition: parent-owner warning (2026-12-17, D9)

`New-OZODirectoryWithSecurity` now writes a **warning** (and still creates
the folder) when the nearest existing parent is owned by anyone other than
Administrators, SYSTEM, TrustedInstaller or the running account, or its
owner can't be read. Drop-in notes for callers:

- **No change for the default locations:** `C:\` (TrustedInstaller),
  `C:\ozo-lab` and other folders created elevated in `C:\`
  (Administrators), `C:\ProgramData` (SYSTEM), `%TEMP%` and the profile
  (the running user) give no warning.
- **Warnings go to the warning stream only,** not to OZOLogger. A script
  that wants it in its event log must capture it
  (`-WarningVariable`) and log it itself; none does today.
- **`-WarningAction Stop`** on the call turns it into a terminating error
  before anything is created, so a caller that passes it refuses
  foreign-owned parents. Pass the parameter: `$WarningPreference = "Stop"`
  reaches the module only from the global scope (a script's top level when
  started with `-File`), not from a function or a script run with `&`
  (consultant, **Verified** 2026-12-17 on 5.1 and 7; PaulBlart's L1).
- **Unit tests** that mock `Get-Acl` in the OZOFiles module scope feed the
  same object to the owner read: a mocked ACL owned by another account
  gives a warning (harmless unless the test asserts no warnings or runs
  with `-WarningAction Stop`). Mock `Get-OZOFilesOwnerSid` (private) to
  control it.
