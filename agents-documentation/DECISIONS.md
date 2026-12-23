# Decisions

Append-only. Newest at the bottom. To change a decision, add a new entry that
supersedes the old one, and note that in the old entry.

## D1: Work on branch `development` for onboarding (2026-12-04)

- **Decision:** onboarding work (agent documentation, then review, docs and
  tests) happens on the `development` branch.
- **Alternatives:** a dedicated agent branch per milestone.
- **Why:** decided by the human, 2026-12-04; the consultant checked the
  branch out before onboarding started.
- **Revisit if:** a milestone grows large enough to want its own branch.

## D2: Bug fixes in 1.2.0 (2026-12-08)

- **Decision:** fix, in minor version 1.2.0, the bugs whose fix changes
  behaviour only from broken to correct, each with a regression test that
  failed on 1.1.0 (characterisation commit a69f300): the
  `OZODirectorySummary` fixes (Validates, folder sizes, explicit child ACEs,
  bracketed child names, probe-free validation so empty folders validate and
  `newestChildWriteTime` isn't the time of the check); `Test-OZOPath`
  probing only with `-Writable` (results unchanged); `Get-OZOFileToBase64`
  on PSDrive paths, read-only files, folders and unreadable files;
  `Set-OZOBase64ToFile` path resolution, False for a missing folder, and
  `ShouldProcess` before any probe or write; `Process` blocks for pipeline
  input; the corrupted `.LINK`; strict mode.
- **Alternatives:** hold every changed result for the human (safer, but
  leaves crashes and wrong results no working caller can rely on).
- **Why:** consultant-approved under the human's "use good judgement",
  2026-12-08, with the rule that anything a working caller could plausibly
  rely on is held (D4). The internal callers (`OZODirectorySummary`,
  `Get-OZOFileToBase64`) were moved off `Test-OZOPath`'s held behaviour to a
  private helper, so they're fixed without changing `Test-OZOPath`'s results.
- **Revisit if:** a caller reports depending on a 1.1.0 result listed here.

## D3: Dependencies (2026-12-08)

- **Decision:** declare OZOLogger 1.1.0 (the version that added
  `Write-OZOProvider`) in `RequiredModules`; keep OZO 1.6.0 although the
  code calls none of its commands.
- **Alternatives:** drop OZO (not sure no caller relies on OZOFiles loading
  it; OZO 1.6.0 moved these functions out of OZO into OZOFiles, so older
  scripts may expect both); make OZOLogger optional with a fallback to
  `Write-Warning` (changes what's logged).
- **Why:** consultant's instruction, 2026-12-08: declare what the code
  needs; don't remove a dependency unless sure. A Module test checks that
  every external command the `.psm1` calls comes from a declared module.
- **Revisit if:** the human decides about OZO (open question in D4).

## D4: Behaviour held for the human (2026-12-08)

Characterised by tests marked "held" so nothing changes silently. Each is a
wrong or surprising result that a working caller could plausibly rely on.

- **Q1** `Test-OZOPath` on files: writable is the inverse of the truth, and a
  read-only file reads as unreadable. A caller may have negated it, or used
  plain `Test-OZOPath` as "is writable". Recommendation: fix (open the file
  to test read and write access) in a release whose CHANGELOG says so
  plainly; no known caller uses it on files.
- **Q2** `Test-OZOPath` says an empty folder isn't readable; a caller may use
  it as "has content". Recommendation: fix with Q1.
- **Q3** `Test-OZOPath -Writable -WhatIf` returns False. Recommendation: run
  the probe with `-WhatIf:$false` and document it (the OZO Lab scripts
  already pass `-WhatIf:$false`).
- **Q4** `Get-OZOFileIsLocked` returns True for a read-only file, contrary to
  its help. Recommendation: fix (open for read with no sharing) with Q1.
- **Q5** literal paths: public path parameters treat `[`/`]` as wildcards.
  Recommendation: `-LiteralPath` semantics, since `*` and `?` can't appear in
  Windows file names, so only a wildcard matching exactly one item would
  change.
- **Q6** hidden and system items are skipped by the recursive functions.
  Recommendation: an opt-in `-Force` switch, default unchanged.
- **Q7** invalid Base-64 raises a `MethodInvocationException` wrapping a
  `FormatException`: terminating inside a caller's `try` or with
  `-ErrorAction Stop`; otherwise it writes the error and returns False
  (before D5, True if a file already existed at Path). Recommendation: keep
  this (callers may catch it); the help now describes it.
- **Q8** drop OZO from `RequiredModules`? Recommendation: keep until a major
  version.

## D5: Two more bug fixes in 1.2.0, found by Commela (2026-12-08)

- **Decision:** (1) `OZODirectorySummary` reads access rules as
  `SecurityIdentifier` (`GetAccessRules`) instead of translating `.Access`'s
  NTAccount references, so folders whose ACL holds ALL APPLICATION PACKAGES
  (Program Files, Windows, `$PSHOME`) are summarised instead of throwing in
  the constructor, and child items with such rules are no longer problem
  paths. (2) `Set-OZOBase64ToFile` returns False when the write fails, even
  if something already exists at Path.
- **Alternatives:** for (1), translate each ACE with a fallback to the SID
  string, or record the root as a problem path. Reading the rules as SIDs
  is simpler and can't fail, gives the same SID strings for every rule that
  did translate, and treats root and children alike (children had been
  recorded as problem paths, also wrong: they were readable). For (2),
  catch and return False always; rejected, because it would stop the error
  reaching a caller's `try` (Q7).
- **Why:** consultant-approved for 1.2.0, 2026-12-08 (broken to correct).
  Regression tests: 5 fail on 5bc5a91 in pwsh 7 and 5.1, pass after.
- **Revisit if:** none expected.

## D6: Review fixes from Contesta and PaulBlart (2026-12-08)

- **Decision:** consultant-approved for 1.2.0: M1, `Test-OZOPath`'s probe
  is one `FileStream` (`CreateNew`, `DeleteOnClose`) created by the
  private `New-OZOFilesProbeFile` (`ShouldProcess`, so `-WhatIf` still
  gives False: Q3 held), in the folder `Get-Item` already resolved (or
  the literal Path when `Get-Item` returns nothing, as 1.1.0 probed
  `Lab [1]`); L1, `Set-OZOBase64ToFile` checks its folder literally
  (`WildcardPattern.Escape`); L3, it returns False and writes nothing for
  a non-FileSystem path or a `\\?\`/`\\.\` device path. Test safety
  hardened (Contesta F1, F2): .NET-write wrappers accept only fully
  qualified TestDrive paths; AST inventories of commands and static .NET
  calls.
- **Behaviour change to note:** a drop-box folder (create allowed, delete
  denied) was False with a leftover probe file; it is now True with
  nothing left. True is the honest answer to "can files be written here".
- **Held for the human:** alternate data streams (pwsh 7 writes, 5.1
  fails); public `-LiteralPath` (Q5).
- **Tests that fail on 0bdcc1f (both editions, 10):** variable path
  returns False; .NET path guard with the process directory moved; both
  wrappers guarded; command inventory; static .NET inventory; probe leaves
  nothing when removing would fail; `a[1]` beside `a1` leaves nothing;
  probe goes through the guarded wrapper; drop box; `Lab [1]` leaves no
  probe. The new pins (Q5, Q6, F3, F6-F9, M03, junctions, log message,
  registry/device paths, ADS) pass on 0bdcc1f by design.

## D7: Drop-box folders report writable (2026-12-08)

- **Decision:** keep 1.2.0's answer: `Test-OZOPath -Writable` on a folder
  where files can be created but not deleted returns True and leaves
  nothing behind (1.1.0 returned False and left its probe file there).
- **Why:** True is the honest answer to "can files be written here", and
  the leftover probe file was a real bug. The human confirmed it before the
  1.2.0 merge-release, agreeing with Pshelly and the consultant.
- **Revisit if:** a caller relies on drop boxes reporting not writable.

## D8: Consolidated ACL functions fail closed, narrowing is opt-in (2026-12-15)

- **Decision:** `New-OZODirectoryWithSecurity` reads the ACL back, refuses links in any parent and needs `-CreateParents` to create missing ones; `Get-OZOAclWriter` reports every non-trusted writer and a non-admin owner by default, with opt-in `-IdentityFilter`, `-ExcludeInheritOnly` and `-Right` to narrow it; `Set-OZOBase64ToFile` refuses `//?/` and `//./` device paths (a fix to its published guard).
- **Alternatives:** copy the scripts' versions unchanged.
- **Why:** .NET silently returns an existing folder without applying the ACL (Pshelly, verified); PaulBlart's review. The human asked for fixes now rather than later.
- **Revisit if:** a caller needs to create into an existing folder tree it doesn't control.

## D9: Warn about the owner of the nearest existing parent (2026-12-17)

- **Decision:** `New-OZODirectoryWithSecurity` reads the owner of the nearest existing parent folder (after refusing a reparse point, before creating anything) and writes a warning, but still creates the folder, when the owner is none of Administrators (S-1-5-32-544), SYSTEM (S-1-5-18), TrustedInstaller (S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464) and the account running the function, or when the owner can't be read. The warning names the folder, the owner (account and SID) and what to do. Not under `-WhatIf`. Private seam `Get-OZOFilesOwnerSid` for the tests.
- **Why:** PaulBlart's Low (Prerequisites review `e2170d0`): an owner can always change permissions, so a parent that another local account created (Authenticated Users can create folders in `C:\`) could later be used to swap the new folder. The human decided 2026-12-17: warn, don't refuse.
- **TrustedInstaller accepted:** it owns `C:\` itself (checked on ZA-XPS-8940), `C:\Windows` and `C:\Program Files`; without it every folder created directly in `C:\` (such as `C:\ozo-lab`) would warn. It is a service SID (derived from the service name, the same on every machine; a test checks it against `NT SERVICE\TrustedInstaller`), and only the Windows servicing stack runs as it.
- **Running account accepted:** a folder it owns is already under its control, so its owning the parent adds nothing another account could exploit; without it, every folder created in the user's own profile (owned by the user) would warn. Residual, documented in the help: when run elevated, programs the same account runs unelevated can still change such a folder (Microsoft doesn't treat UAC as a security boundary).
- **Not checked (kept to the light fix):** the parent's permissions (Delete/DeleteChild by others, see `Get-OZOAclWriter`) and the owners of folders above the nearest parent. An individual administrator's account owning the parent warns (only the group is accepted); the warning says what to do.
- **Owner can't be read:** warn rather than stay silent, since "can't tell" isn't "safe"; but don't refuse, because the decision was warn-only and a non-elevated caller may lack READ_CONTROL on a parent it can create in (for example `C:\Windows\Temp`).
- **Revisit if:** the human wants refusal, or callers report false warnings in normal locations.

## D10: The held behaviour is settled for 1.4.0 (2026-12-22)

- **Decision (the human, 2026-12-22, agreeing with the consultant's
  recommendations):** in 1.4.0,
  - **Q1, Q2 fixed:** `Test-OZOPath` on a file opens it to test read and
    write access (no more inverted writability; a read-only file is
    readable); an empty folder is readable. The CHANGELOG says so plainly.
  - **Q4 kept (reversed the same day):** `Get-OZOFileIsLocked` keeps its
    1.3.0 meaning, "can't be opened for writing" (read-only and
    write-denied files return True). D4's premise, "contrary to its help",
    was stale: the 1.2.0 help already documents this. Pshelly's step-1
    version (open for read, no sharing) would have flipped read-only,
    write-denied and read-denied files, so the human chose to keep it.
  - **Q3:** `Test-OZOPath -Writable` runs its probe with `-WhatIf:$false`,
    so `-WhatIf` no longer changes the answer; documented in the help (the
    probe is deleted on close and never touches an existing file).
  - **Q5 opt-in:** a new `-LiteralPath` parameter (alias `-PSPath`) on the
    public path functions; `-Path` keeps its wildcard reading.
  - **Q6 opt-in:** a `-Force` switch on the recursive functions includes
    hidden and system items; default unchanged. `-Force` also accepts a
    hidden folder given as the path, as PowerShell's own `-Force` does (the
    human, 2026-12-22, after step 2 first limited it to items inside).
  - **Q5 detail:** `-LiteralPath` takes no pipeline input, so piped
    `Get-ChildItem` output still binds to `-Path`; the 1.3.0 parameter
    positions are restated explicitly and pinned.
  - **Q7 kept:** invalid Base64 still throws; the help already says so.
  - **Q8 done now:** OZO is dropped from `RequiredModules`.
  - **Alternate data streams:** `Set-OZOBase64ToFile` returns False and
    writes nothing for a path naming a stream (a `:` after the drive
    letter), in both editions.
- **Why Q5 is opt-in, not the default:** OZO-AD-Manage-Delegations passes
  `WildcardPattern.Escape`d paths to `Test-OZOPath`
  (`ozo-ad-manage-delegations.ps1:325`); reading `-Path` literally would
  keep the escape characters and break a folder such as `Lab [1]`.
- **Why Q8 is safe in a minor release:** the module calls none of OZO's
  functions (checked 2026-12-22 against OZO's `FunctionsToExport`), and
  every known caller (eight scripts) names OZO in its own `#Requires`.
  Remaining cost: an outside script that used OZO's functions while
  requiring only OZOFiles would stop finding them; none is known.
- **Why Q1 and Q2 aren't a major release:** they are wrong results
  contrary to the help (broken to correct, D2); no known caller uses
  `Test-OZOPath` on files or relies on empty folders reading unreadable
  (the three callers test folders, with `-WhatIf:$false`).
- **Revisit if:** a caller reports relying on any of the old results.

## D11: Review findings fixed in 1.4.0, not deferred (2026-12-22)

- **Decision (the human, 2026-12-22, agreeing with the consultant):** fix
  in 1.4.0 PaulBlart's two low findings in `Set-OZOBase64ToFile` (L1:
  refuse reserved device names CON, PRN, AUX, NUL, COM0-9, LPT0-9 and the
  superscript forms; L2: return False for a path that can't be resolved,
  instead of throwing) and Contesta's two older bugs (Test-OZOZoneIdentifier
  returning True on 5.1 for a missing bracketed path; Test-OZOPath
  -Writable probing the process folder for a non-FileSystem path).
- **Alternatives:** fix L1 only and document L2; defer all to 1.4.1.
- **Why:** each is a wrong result contrary to the help (D2), small, and
  testable; fixing before Contesta's final run cost one Pshelly job each.
- **Detail (Pshelly):** both refusals sit inside the ShouldProcess branch
  like the existing ones, so `-WhatIf` still returns nothing; L2's catch
  falls through to the existing "not a file path" refusal. A reserved name
  in an intermediate folder part isn't refused: no device route exists.
- **Revisit if:** a caller relied on the old throw (none known).
