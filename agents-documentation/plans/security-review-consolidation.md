# Security review: OZOFiles 1.3.0 consolidation (Phase 1)

PaulBlart, 2026-12-15. Read-only review of the six new functions in
`OZOFiles/OZOFiles.psm1` (uncommitted on `development`) and of the local
copies still used by OZO-Lab-Customize-ISOs and OZO-Lab-Implement-Prerequisites
until Phase 2. Fixes go to Pshelly; each security fix needs a test that fails
on the current code.

**Counts:** critical 0, high 0, medium 2, low 4, informational 6.

## Threat model (short)

- **Asset:** folders that elevated scripts create as admin-only and then
  fill with downloads, ISOs, build files and staged answer files. Whatever
  lands there is later run or applied elevated (or as SYSTEM in lab VMs).
- **Attacker:** a local non-admin account on the same host, such as the lab
  operator account (D20 gives it Modify in `Builds\*`) or any other
  interactive user. Remote attackers are out of scope for these functions.
- **Goal:** get the elevated script to write into, or read from, a place
  the attacker controls (junction or owned folder), to tamper with content
  after it was checked or to redirect an elevated write (CWE-59, CWE-367).
- **Context that lowers likelihood:** the lab host is a single human's
  machine, and the current callers already validate the lab folder.
  OZOFiles is a published, general module, though, so its contract matters
  beyond these callers.

## Verified during the review (local probes, PowerShell 7 and 5.1)

- `Get-Acl` on a junction reads the **junction's own** security descriptor,
  not the target's. So if the leaf is swapped for an attacker's junction
  before the readback, the owner check catches it (a non-admin can't make
  Administrators the owner). Good.
- Conditional (callback, `XA`) Allow ACEs **are** returned by
  `GetAccessRules`; both `Test-OZOAdminOnlyAcl` and `Get-OZOAclWriter`
  see them. (I suspected otherwise from memory; I was wrong.)
- A null DACL (`D:PNO_ACCESS_CONTROL`) reads as protected with one rule
  (Everyone), so `Test-OZOAdminOnlyAcl` returns False. Good.
- `Resolve-OZOFilesLiteralPath -LiteralPath '//?/C:/Windows'` returns
  `\\?\C:\Windows` (see finding 4).

## Findings

### 1. Medium: New-OZODirectoryWithSecurity verifies the leaf only, not the parents it creates or walks through

- **Status (Pshelly, 2026-12-15):** Fixed. Parent must exist (`DirectoryNotFoundException`) unless `-CreateParents`, which creates and checks one level at a time; any reparse point in the nearest existing parent or above fails closed before creating, and the leaf plus all parents are re-checked after. Existing-parent ownership/writers documented, not enforced (C:\ is TrustedInstaller-owned and creatable by Authenticated Users, so enforcing would break the Prerequisites staging call). Tests: missing parent, per-level mismatch, parent and grandparent junction, leaf and parent swapped during creation.

- **Location:** `OZOFiles.psm1:1055-1071` (and the wrapper at 508-546).
- **Weakness:** CWE-367 (TOCTOU), CWE-59 (link following).
- **Attack:** the existence check and the readback cover the leaf only.
  If a parent is missing, the attacker (who can create folders in the
  nearest existing ancestor, e.g. `C:\`, where Authenticated Users can
  create folders by default, or `C:\ProgramData`) creates it first, either
  before the run or in the window, as their own folder or as a junction.
  .NET silently uses it (the same "existing folder returned" behaviour
  Pshelly found), creates the admin-only leaf inside, the readback of the
  leaf matches, and the function returns success. Afterwards:
  - with an attacker-owned parent, the attacker grants themselves
    DeleteSubdirectoriesAndFiles on it, renames the admin-only leaf away
    and puts a junction or their own folder in its place;
  - with a parent junction, they retarget it later.
  Either way the caller's next elevated write by path goes where the
  attacker chooses: tampered downloads or ISOs, or an arbitrary-location
  write as administrator.
- **Same gap for existing ancestors:** the function doesn't check that an
  existing ancestor is not a junction and not changeable by a non-admin.
  The help says to run `Get-OZOReparsePoint -Ancestors` first, but that
  can't cover parents this call creates, and a writable (not linked)
  parent is enough for the swap.
- **Likelihood:** needs a local non-admin and a missing or non-admin-writable
  ancestor. Current Phase 2 callers create inside folders they've already
  validated, so they're not exposed today; a future caller passing a
  deep, new path would be.
- **Fix direction (Pshelly):** either refuse to create missing parents
  (new function, so the default can be strict; offer an opt-in switch), or
  create them one level at a time with the same check-create-readback as
  the leaf. After creation, run the equivalent of
  `Get-OZOReparsePoint -LiteralPath $fullPath -Ancestors` and fail closed
  on any hit. Document that the nearest existing ancestor must not be
  changeable by non-admins (`Get-OZOAclWriter` plus an owner check, see
  finding 2). **Tests:** a pre-created parent junction pointing at a temp
  folder must make the function throw; a pre-created parent folder that
  isn't admin-owned must make it throw (or need the opt-in).

### 2. Medium: Get-OZOAclWriter ignores the owner, and drops OWNER RIGHTS entries unconditionally

- **Status (Pshelly, 2026-12-15):** Fixed, by default. A non-admin owner is returned unless an OWNER RIGHTS entry applying to the item replaces its implicit rights; OWNER RIGHTS Allow rights then count, honouring `-ExcludeInheritOnly`; the implicit right counts only when `-Right` includes ChangePermissions. No "why" property added (would widen the output contract; easy to add if wanted). Tests include owner S-1-5-32-545 with only Administrators/SYSTEM entries returning Users.

- **Location:** `OZOFiles.psm1:605` (`$skippedSids`) and 619-639.
- **Weakness:** CWE-732 (incorrect permission assignment not detected).
- **Problem:** the owner of an object has implicit READ_CONTROL and
  WRITE_DAC unless an OWNER RIGHTS (S-1-3-4) entry overrides that. The
  function never reads the owner, and it always skips OWNER RIGHTS entries.
  So a folder owned by a non-admin, with a DACL of only Administrators and
  SYSTEM, returns **no writers**, although the owner can rewrite the DACL
  and then do anything. Equally, an OWNER RIGHTS entry granting Modify is
  ignored even when the owner is a non-admin. Skipping S-1-3-4 is only safe
  when the owner is Administrators or SYSTEM.
- **Attack:** the pre-planted-folder case: a non-admin creates the folder
  a script will later check with this function, sets a protected
  admin-only DACL, and stays the owner. The function answers "nobody else
  can change it", and the elevated script trusts the folder.
- **Fix direction (Pshelly):** read the owner (`GetOwner(SecurityIdentifier)`);
  if it isn't Administrators or SYSTEM, report it as a writer when there is
  no OWNER RIGHTS entry, or when an OWNER RIGHTS Allow entry grants a
  counted right (honouring `-ExcludeInheritOnly` and `-Right`). Consider a
  property saying why (owner vs entry). Note: Lab-Customize-ISOs' "results
  identical" claim would change (files owned by the operator would now
  report the operator, whom that caller already excludes). Whether the
  owner is reported by default or behind a switch is the human's call;
  security-wise I recommend by default, since the function is new and its
  stated contract is "accounts that can change it". **Test:** a security
  object owned by S-1-5-32-545 with only Administrators/SYSTEM entries must
  return Users.

### 3. Low: owner-less Security leaves the pre-plant race open (known residual)

- **Status (Pshelly, 2026-12-15):** Fixed. With an owner-less Security the owner must be Administrators, SYSTEM or the running account. Test: mocked readback owned by S-1-5-32-545 throws `UnauthorizedAccessException`.

- **Location:** `OZOFiles.psm1:1064-1066`.
- **Problem:** as Pshelly noted, when Security names no owner, a non-admin
  can create the folder in the window with identical explicit rules and
  protection, and the readback passes; as owner they keep WRITE_DAC.
- **Why low:** the admin-only object always names the owner, and all
  planned callers use it. A third-party caller with a custom Security is
  the exposure.
- **Fix direction (Pshelly):** when Security names no owner, accept only
  Administrators, SYSTEM or the process's own user SID as the actual owner
  (what Prerequisites' `NewSecureDirectory` does today), else throw.
  **Test:** mock the readback to return a matching ACL owned by another SID
  with an owner-less Security; expect `UnauthorizedAccessException`.

### 4. Low: the device-path rejection can be bypassed with forward slashes

- **Status (Pshelly, 2026-12-15):** Fixed. The device-path test also runs after `GetFullPath`. Tests: `//?/C:/Windows`, `//./C:/Windows`, `\\?\C:/Windows` raise `ArgumentException`. Note: published `Set-OZOBase64ToFile` (1.2.0) has the same pre-normalisation check and accepts `//?/` paths; not changed here. **Update (Pshelly, 2026-12-15):** `Set-OZOBase64ToFile` fixed too: its check now matches either separator (`^[\\/]{2}[?.][\\/]`), so `//?/` and `//./` return False before any probe or write (1.2.0 wrote through them, verified outside the suite). Inline rather than `Resolve-OZOFilesLiteralPath`, which throws and normalises, to keep the published False-return and written path unchanged. Test (fails on 1.2.0): `Base64.Tests.ps1`, device-path cases assert no error and no probe or write call. No other function has the pattern.

- **Location:** `OZOFiles.psm1:325-330` (`Resolve-OZOFilesLiteralPath`).
- **Problem:** the `^\\\\[?.]\\` test runs before `GetFullPath`, which then
  turns `//?/C:/x` into `\\?\C:\x` (verified). Device paths skip Win32
  normalisation (trailing dots and spaces, reserved names such as `CON`),
  so a later check and a later use can name different objects.
- **Why low:** the path comes from the calling script, not usually from an
  attacker; this mostly undermines a guard the module promises.
- **Fix direction (Pshelly):** apply the test (for both separators) after
  `GetFullPath` too. **Test:** `//?/C:/Windows` and `//./C:/x` must raise
  `ArgumentException`.

### 5. Low: Lab-Customize-ISOs' current local copy, staging-folder race without an owner check

- **Status (Pshelly, 2026-12-15):** Left: the code is in the OZO-Lab-Customize-ISOs repo, outside this task. Recorded as a Phase 2 step in `consolidation-notes.md` (`TestMountFolder` with `Test-OZOAdminOnlyAcl -RequireAdminOwner` and `Get-OZOReparsePoint -Ancestors`).

- **Location:** `OZO-Lab-Customize-ISOs/ozo-lab-customize-isos.ps1:583-600`
  (`NewDirectoryWithSecurity`), used by `PrepareStaging` at 736-766;
  `TestMountFolder` at 725-734.
- **Problem:** `PrepareStaging` removes a leftover staging folder, then
  creates it, then checks only `TestAdminOnlyAcl`, which ignores the owner.
  An account that can create entries in `Mount` can loop-create
  `<label>.staging` with a protected Administrators/SYSTEM DACL; it passes,
  robocopy copies the build files in, and the attacker, as owner, can
  rewrite the DACL and change staged files after `CheckBuildFiles` has
  verified their signatures (Linux path, line 1330), so a tampered answer
  file or script reaches the ISO and runs as root/SYSTEM in the lab VM.
- **Why low:** D20 makes `Mount` admin-only and Prerequisites enforces it,
  so normally no non-admin can create entries there. But Customize-ISOs
  itself only checks that `Mount` exists, so a lab folder that drifted
  (permissions changed by hand, older layout) would expose it.
- **Fix direction (Pshelly):** Phase 2's move to `New-OZODirectoryWithSecurity`
  closes the owner gap (the admin-only object names the owner). Also make
  `TestMountFolder` check that `Mount` is admin-only, admin-owned and not
  a reparse point. If Phase 2 is far off, add the owner check
  (Administrators or SYSTEM) after creation in the local copy now.
  **Test:** a mocked `Get-Acl` returning an admin-only DACL owned by a user
  SID must make `PrepareStaging` return False.

### 6. Low: Test-OZOAdminOnlyAcl doesn't check the owner (documented)

- **Status (Pshelly, 2026-12-15):** Fixed, opt-in: `Test-OZOAdminOnlyAcl -RequireAdminOwner` (default unchanged, matching the sources; making it default is the human's call).

- **Location:** `OZOFiles.psm1:1160-1214`.
- **Problem:** same root cause as finding 2: a non-admin-owned folder
  returns True. It's documented in the help, and Prerequisites checks the
  owner separately, but Customize-ISOs (finding 5) shows a caller relying
  on it alone.
- **Fix direction (Pshelly):** add an opt-in `-RequireAdminOwner` (or make
  the owner check default, the human's call since this mirrors the
  sources) so callers can't forget. **Test:** owner S-1-5-32-545 with the
  switch returns False.

### 7. Informational: Get-OZOReparsePoint is sound for what it claims

- **Status (Pshelly, 2026-12-15):** Taken: help and docs page now name hard links and subst/mapped drive letters as not found. Trailing-dot/space names not chased (unverified, low value).

- Fails closed on unreadable entries; reads each entry's own attributes;
  never enters a link; ancestors come from the path text, so each is
  tested. Limits worth a line in the help: it's point-in-time (already
  said); it doesn't detect hard links to files, drive letters that are
  `subst` or mapped (not reparse points), or a name with a trailing dot or
  space created through `\\?\`, which the recursion may re-open as a
  different, normalised name. The last one is from memory and unverified;
  low value to chase.

### 8. Informational: Test-OZOZoneIdentifier fails open

- **Status (Pshelly, 2026-12-15):** Taken: help and docs page say never to base a trust decision on the mark.

- Mark of the Web is a hint, not a security control (anyone who can write
  the file can remove it). Fine for the current warning-only use; the help
  already says False means "no mark found". Callers must not base a trust
  decision on it.

### 9. Informational: narrowing Get-OZOAclWriter weakens it

- **Status (Pshelly, 2026-12-15):** Left: the human's decision for Installer-Customizer in Phase 2; nothing to change in the module.

- Installer-Customizer's planned `-Right 'WriteData, AppendData,
  ChangePermissions, TakeOwnership'` and `-IdentityFilter` (four broad
  groups) miss Delete, WriteAttributes and DeleteSubdirectoriesAndFiles,
  and any specific user or group SID. WriteAttributes alone can turn an
  empty folder into a junction. Security-wise the default set is better;
  it's the human's decision (more warnings), as Pshelly noted.

### 10. Informational: add a leaf reparse-point check after creation

- **Status (Pshelly, 2026-12-15):** Fixed: the leaf and all parents are checked for reparse points after creation (tested with a leaf and a parent swapped for junctions while the readback matched).

- `OZOFiles.psm1:1062-1071`. The owner/rule readback already catches a leaf
  swapped for a junction (verified that `Get-Acl` reads the junction
  itself), but a direct `Test-OZOFilesReparsePoint` on the leaf before
  returning is cheap defence in depth and doesn't depend on Security
  naming an owner.

### 11. Informational: Lab-Implement-Prerequisites' current local copy is adequately guarded

- **Status (Pshelly, 2026-12-15):** No change needed (as reviewed).

- `ozo-lab-implement-prerequisites.ps1:2484-2517`. The race exists in
  `NewDirectoryWithSecurity`, but `NewSecureDirectory` checks owner
  (Administrators, SYSTEM or the running account), admin-only DACL and
  emptiness afterwards. Its staging folder name carries 32 random bits next
  to a validated lab folder, `Mount` sits inside a lab folder that passed
  `TestLabAcl`, and the temp folder is in the elevated account's own
  `%TEMP%`. No change needed before Phase 2. Keep the owner and emptiness
  checks after Phase 2, as the notes say.

### 12. Informational: New-OZOAdminOnlyDirectorySecurity is correct

- **Status (Pshelly, 2026-12-15):** No change needed (as reviewed).

- Protected, inherited entries not copied, owner Administrators, only
  Administrators and SYSTEM with CI|OI Full Control, no CREATOR OWNER or
  OWNER RIGHTS. The Installer-Customizer owner change needs elevation, which
  its real runs have.

## Scope

- **Read in full:** `consolidation-notes.md`; the six functions and the
  private helpers they use (`OZOFiles.psm1` lines 221-546, 551-641,
  874-1077, 1160-1214, 1314-1365).
- **Sampled:** Lab-Customize-ISOs (lines 355-380, 495-600, 660-805,
  939-1045, 1299-1330); Lab-Implement-Prerequisites (1205-1330, 1395-1410,
  1655-1680, 2425-2535; D20/D22 in its DECISIONS.md); Installer-Customizer
  call sites only.
- **Not checked:** the unit tests themselves (Contesta's job); Lab-Create-VMs,
  Support-Doctor and Installer-Customizer beyond grep; PSScriptAnalyzer and
  other tooling not run (no dependency changes, so no `osv-scanner` run).
- **Probes:** in-memory security descriptors and one junction in my own
  `%TEMP%`, removed afterwards; nothing outside the host, no repo files
  changed.
