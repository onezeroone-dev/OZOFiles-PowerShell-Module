# Knowledge

Labels: **Verified** (observed or tested, with evidence) · **Inferred**
(reasoned, not tested) · **Hypothesis** (to be tested)

## Environment and commands

- **Tests (Pester 5.5+, unelevated, both editions):**
  - `pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1`
  - `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tests\Invoke-UnitTests.ps1`

  Exit 0 only when the whole run passed; refuses an elevated session; warns
  about skipped tests. **Verified** 2026-12-15 (Contesta, 1.3.0 uncommitted,
  Pester 6.2.0, pwsh 7.6.11 and 5.1.26100.10248): 315 passed, 0 failed,
  0 skipped in each edition; PSScriptAnalyzer 1.25.0: 0 findings.
  Earlier: **Verified** 2026-12-08 (Pester 6.2.0): 165 passed,
  0 failed in pwsh 7 and in 5.1.26100 (after D6). Characterisation run on 1.1.0
  (commit a69f300): 34 failures in each edition, all expected.
- **Static checks:** `Invoke-ScriptAnalyzer -Path . -Recurse -Settings
  .\PSScriptAnalyzerSettings.psd1`. **Verified** 2026-12-08 (PSScriptAnalyzer
  1.25.0): 0 findings, also at Information severity.
- **Test safety layers** (`Tests/Support/`): all file work is in Pester's
  `TestDrive:`. The lists live in `Import-OZOFilesUnderTest.ps1`:
  `$OZOTestGuardedCommands` (New-Item, Remove-Item, Set-Content,
  Add-Content, Clear-Content, Set-Item, Clear-Item, Copy-Item, Move-Item,
  Rename-Item, Set-Acl) get module-scope mocks that refuse any target
  outside TestDrive, then call the real cmdlet with the calling function's
  `-WhatIf` (a mock body doesn't inherit `$WhatIfPreference`; see
  `Get-OZOCallerWhatIf`). `$OZOTestGuardedWrappers` (the private
  `Write-OZOFilesByteArray` and `New-OZOFilesProbeFile`, the only static
  .NET writes) are guarded by `Assert-OZOTestDriveDotNetPath`, which accepts
  only fully qualified `X:\` paths inside TestDrive, because .NET resolves
  relative paths against `[Environment]::CurrentDirectory` (Contesta's
  mutant M37 wrote a real file to the repo root through the old,
  location-based check), then run the real wrapper. AST tests in
  `Module.Tests.ps1` check that every command the module calls is guarded,
  on `$OZOTestReadOnlyCommands`, or defined in the module, and that the
  static .NET File/FileStream calls are exactly the known four.
  `Write-OZOProvider` is replaced by a recording double. Tests that change
  `[Environment]::CurrentDirectory` restore it in `finally`.
- **Shared pitfalls:** read
  `~/Git/Orchestrator/claude/knowledge/powershell-pitfalls.md` before
  PowerShell or Pester work.

## Architecture and key facts

- One script module, `OZOFiles/OZOFiles.psm1`, version 1.2.0 on
  `development` (1.1.0 on the Gallery), `PowerShellVersion = '5.1'`,
  `CompatiblePSEditions` Desktop and Core, strict mode, explicit
  `FunctionsToExport` (6 functions), `VariablesToExport = @()`. Exports:
  Get-OZOChildWriteTime, Get-OZODirectorySummary, Get-OZOFileIsLocked,
  Get-OZOFileToBase64, Set-OZOBase64ToFile, Test-OZOPath. Class:
  `OZODirectorySummary`. Private: `Test-OZOFilesReadable` (correct
  readability, writes nothing; used by the class), `Write-OZOFilesByteArray`
  (WriteAllBytes wrapper). **Verified** 2026-12-08.
- `RequiredModules`: OZO 1.6.0 (unused by the code, kept: see D3) and
  OZOLogger 1.1.0 (`Write-OZOProvider`, added in OZOLogger 1.1.0, is called
  by `OZODirectorySummary.ValidateEnvironment()`). OZO doesn't require
  OZOLogger, so 1.1.0 depended on it undeclared. **Verified** 2026-12-08.
- The manifest is UTF-8 with BOM (it was UTF-16 LE until 1.2.0).
- `SupportsShouldProcess` stays on the read-only functions
  (Get-OZOChildWriteTime, Get-OZOFileToBase64, Test-OZOPath) only so that
  callers passing `-WhatIf`/`-Confirm` keep working; suppressed in
  PSScriptAnalyzer with that justification. Set-OZOBase64ToFile now calls
  `ShouldProcess` before its probe and write.
- Known callers (2026-12-08 grep of the Orchestrator): AD-Active-Users-Report,
  AD-Lab-Create-VMs, AD-Manage-Delegations, OZO-Lab-Create-VMs and
  OZO-Linux-Lab-Create-VMs call `Test-OZOPath -Writable` on folders only;
  AD-Windows-Enumerate-Directory-Users calls `Get-OZODirectorySummary`. All
  also require OZOLogger. Gallery downloads: 57 (2026-12-08).

## Pitfalls and fixes

Observed 2026-12-08 in pwsh 7 and 5.1 by the characterisation suite on
1.1.0. Fixed in 1.2.0 unless marked **Held** (see DECISIONS.md D2 and the
open questions in D4).

- **Fixed:** `OZODirectorySummary` never set `Validates` to False
  (`-eq` for `=`); `totalSizeBytes` counted each subfolder as 1 byte
  (PowerShell's intrinsic `.Length` of 1 on a DirectoryInfo); explicit child
  ACEs were never collected (`Where-Object IsInherited` on the ACL object);
  children named with `[`/`]` became problem paths (`Get-Item -Path`);
  `newestChildWriteTime` was always the time of the check, because the
  readability check wrote a probe file into the folder; an empty folder
  logged an error event and didn't validate.
- **Fixed:** `Test-OZOPath` wrote its probe file even without `-Writable`
  (so `Get-OZOChildWriteTime` wrote into the folder it inspected).
- **Fixed:** `Get-OZOFileToBase64` failed on PSDrive paths (passed
  `Resolve-Path`'s `TestDrive:\...` to .NET), returned "File not found" for
  read-only files, and threw on a non-empty folder.
- **Fixed:** `Set-OZOBase64ToFile` wrote nothing for a bare file name,
  resolved relative and PSDrive paths with .NET (process directory), returned
  `$null` instead of False for a missing folder, and ignored
  `ShouldProcess` (`-WhatIf` was safe only by accident).
- **Fixed:** pipeline functions processed only the last item (no `Process`
  block); `Get-OZOFileIsLocked -Path @(a,b)` returned one wrong True.
- **Fixed:** a `# Parameters` comment right after `#>` corrupted
  `Get-OZOFileIsLocked`'s `.LINK`.
- **Fixed in 1.4.0 (Q1, D10); was held:** `Test-OZOPath` on a file: normal file readable True,
  writable **False**; read-only file readable **False**, writable **True**.
- **Fixed in 1.4.0 (Q2, D10); was held:** `Test-OZOPath` said an empty folder isn't readable.
- **Fixed in 1.4.0 (Q3, D10); was held:** `Test-OZOPath -Writable -WhatIf`
  returned False (probe skipped).
- **Kept (Q4, D10):** `Get-OZOFileIsLocked` returns True for a read-only
  file, as its help (since 1.2.0) documents: it means "can't be opened for
  writing".
- **Opt-in in 1.4.0 (Q5, D10): `-LiteralPath`; `-Path` keeps this:** public path parameters use `-Path` (wildcard) semantics, so
  a user-supplied path containing `[` or `]` fails.
- **Opt-in in 1.4.0 (Q6, D10): `-Force`; the default keeps this:** `Get-ChildItem` without `-Force` skips hidden and system
  items in `Get-OZODirectorySummary` and `Get-OZOChildWriteTime`, and
  access-denied folders are written as errors rather than recorded as
  problem paths.
- **Kept (Q7, D10):** `Set-OZOBase64ToFile` with invalid Base-64 raises a
  `MethodInvocationException` wrapping a `FormatException`: terminating
  inside a caller's `try` or with `-ErrorAction Stop`; otherwise it writes
  the error and returns False (before fix D5 it returned True if a file
  already existed at Path). Any existing file is left unchanged.
- **Fixed (D5):** `Get-OZODirectorySummary` returned no object for a folder
  whose own ACL holds `ALL APPLICATION PACKAGES` (S-1-15-2-1): `Get-Acl`'s
  `.Access` gives NTAccount references, and that one doesn't translate back
  to a SID. Now reads `GetAccessRules($true, $x, [SecurityIdentifier])`, so
  no translation happens (root and children).
- **Fixed (D5):** `Set-OZOBase64ToFile` returned True after a failed write
  when something already existed at Path (it only ran `Test-Path`). The
  wrapper now returns True on success and raises a terminating error for the
  calling statement on failure, so the assignment never completes.
- **Fixed (D6):** `Test-OZOPath -Writable` used `New-Item` then
  `Remove-Item -Path` (a wildcard), so a failed or mismatched delete left the
  probe file (folders with `[`/`]`, drop boxes). Now one `FileStream`
  (`CreateNew`, `DeleteOnClose`) in the folder `Get-Item` resolved, or the
  literal Path when `Get-Item` matches nothing (`Lab [1]`, as 1.1.0). A drop
  box (create allowed, delete denied) now reports True (1.1.0: False plus a
  leftover file). `Set-OZOBase64ToFile` escapes the folder for its check
  (L1) and refuses non-FileSystem and `\\?\`/`\\.\` paths (L3).
- **Fixed in 1.4.0 (D10); was held (D6):** `Set-OZOBase64ToFile` to an alternate data stream
  (`f.txt:name`): pwsh 7 writes the stream and returns True; 5.1 raises
  `NotSupportedException` (False outside a `try`).
- **Verified:** `Get-ChildItem -Recurse` follows no junctions in 5.1 or 7
  (a junction loop and an escaping junction are listed, not entered), and
  skips hidden items (not descending hidden folders) but lists system-only
  items. `Get-Item -Path 'Lab [1]'` returns nothing and no error when only
  the literal folder exists, and returns `a1` when `a1` exists beside
  `a[1]`.
- **Mutants run by Pshelly** (scratchpad copies, child processes):
  1.1.0 code vs the D2 suite (34 killed); 5bc5a91 vs D5 tests (5 killed);
  0bdcc1f vs D6 tests (10 killed, listed in D6); "L1 escape removed"
  (Set-OZOBase64ToFile checks `$Directory` unescaped): killed by "checks
  'a[1]' itself, not 'a1'". Contesta's M01-M49 to be added at handoff.
- **Testing without the caller's `try`:** Pester runs every test inside a
  `try`, so a statement-terminating error always propagates there. Use
  `Invoke-OZOOutsideTry` (nested pipeline in the current runspace; mocks and
  guards still apply). `-ErrorVariable` on a failed write shows 3 records
  (nested catch); the error stream has 1. **Verified** 2026-12-08, 5.1 and 7.
- **Verified, kept:** `Get-OZOChildWriteTime` on an empty folder returns
  1970-01-01 with or without `-Oldest` (the old hypothesis that `-Oldest`
  returned the current time was wrong).

## Hypotheses to test

- None open.

## Contesta's mutants (2026-12-08; harnesses in the scratchpad, not kept)

Audit at 0bdcc1f, final run at 7a0338f (each mutant on a plain copy, child
Pester with the process directory in a sandbox). **Killed** (final): M01
Validates; M02 folders in size; M03 inherited child rules; M04 child SIDs;
M06 class uses -Writable; M07 newest inverted; M08 longPaths `-gt`; M09
root SIDs; M10b child SID de-dup; M11 empty folder time; M12
Write-OZOProvider removed; M13 ErrorMessage; M14/M15 Test-OZOFilesReadable;
M16b byte writer; M17-M32 and M34-M36 (see the audit list: -Oldest,
ChildWriteTime, IsLocked, Truncate, ReadAllBytes, Result reset, FileInfo,
ShouldProcess, writtenFile, missing folder, Split-Path); M21 `-Force` in
ChildWriteTime; M27/M44 `-LiteralPath`; M29 Base64 catch error; M37 raw
relative path (now refused by the guard before any write); M41/M42 Q1/Q2
fixed; M45/M49 Process to End; M46; M48 strict mode. New: N01 probe without
DeleteOnClose; N02/N02b CreateNew changed; N05 WildcardPattern.Escape
removed; N06 probe folder from raw Path; N08 probe ShouldProcess bypassed;
N09-N13. **Survived:** M10 (folder's own SID de-dup), M47 (`-Force` in the
summary: hidden items go to problemPaths), N03/N03b (FileSystem provider
check: needs a rooted non-FileSystem provider such as Cert:), N04/N14
(device-path check: the test passes through Test-OZOPath instead), M05
(child `-Path`: needs a child named `x[`), and B1-B4 (redirection, `using
namespace`, FileInfo cast, Activator bypass the AST safety inventories).
Equivalent: M38, N07, M33b. Follow-ups in STATUS.md step 2.

## Contesta's mutants, 1.3.0 (2026-12-15; harness in the scratchpad, not kept)

Each mutant ran on a plain copy against the full pwsh 7 suite; control T00
(comment change) passed. **Killed:** T01 owner compare; T02 protection
check; T03 default-owner list; T07 pre-create reparse check; T08
post-create reparse check; T09 parent walk; T13 device check after
GetFullPath; T15 Set-OZOBase64ToFile `//?/` regex reverted; T16 Deny
counted; T17 GENERIC_WRITE dropped from the mask; T19 CREATOR OWNER not
skipped; T20 OWNER RIGHTS ignored; T21 owner never returned; T22 owner
outside IdentityFilter; T24 Deny skipped in Test-OZOAdminOnlyAcl; T25 any
stream counts as the mark; T26 Get-OZOReparsePoint fails open; T27 Recurse
without `-Force`; T28 unlistable folder swallowed; T29 Ancestors ignored;
T30 Recurse enters links; T31 admin owner not set; T32 Get-Acl `-Path`;
T33 CreateParents ignored; T34 ShouldProcess bypassed; T38 no unwrapping
of MethodInvocationException; T40 Zone check throws. **Survived, then
killed by tests Contesta added:** T04/T05 rule signature without rights or
inheritance/propagation flags; T06 per-level existence re-check removed;
T12 FileSystem provider check removed (Cert:\ reads as rooted); T23
Test-OZOAdminOnlyAcl ignores inherited entries; T39 Get-OZOAclWriter
ignores inherited entries; T11 Test-OZOFilesEntry returns False instead
of raising when attributes can't be read (Pshelly's test denies this
account ReadAttributes on the entry and ListDirectory on its parent: .NET
falls back to listing the parent when GetFileAttributesEx is denied, so
both are needed; unelevated, 5.1 and 7). **Equivalent:** T10 (Test-Path also returns
True for a dangling junction, 5.1 and 7), T14 (first device check: the
second, after GetFullPath, always catches it; GetFullPath keeps `\\?\` in
both editions), T37 (IsPathRooted: FileSystem provider paths are always
rooted). **Survived, open:** none.

## 1.4.0 facts (2026-12-22)

- **Verified (Pshelly):** adding parameter sets made `-Path` named-only;
  1.3.0 positions are restated explicitly (Path=0; Get-OZODirectorySummary
  LongLength=0, Path=1; Set-OZOBase64ToFile Base64=0, Path=1) and pinned in
  `Module.Tests.ps1`. `-LiteralPath` takes no pipeline input, because a
  `PSPath`-by-property binding would take piped `Get-ChildItem` output
  from `-Path`. General entries: `~/Git/Orchestrator/claude/knowledge/powershell-pitfalls.md`.
- **Verified (Pshelly):** `Get-OZOChildWriteTime` relied on the old Q2
  result (empty folder unreadable) for its 1970 answer; it now checks for
  children itself.
- **Verified (Pshelly):** the device-path tests use colon-free UNC forms
  (`\\?\UNC\localhost\C$\...`), because the stream check alone catches
  `C:` forms and would hide a removed device check (N04).
- **Inferred (Pshelly, not run):** a script module doesn't see a caller's
  local `$WhatIfPreference`, so a test setting it locally can't exercise
  `-WhatIf`; pass `-WhatIf` explicitly.

## Contesta's mutants, 1.4.0 (2026-12-22; harness in the scratchpad, not kept)

Each on a plain copy, fresh pwsh 7 child per mutant; control T00 passed
464 in 7 and 5.1. **Killed:** A01 probe without `-WhatIf:$false`; A04
`-Writable` on a file opens for Read; A05 5.1 null-item throw removed
(5.1 only); A06-A09, A20-A22, A27 `-LiteralPath` routed through `-Path`
or Test-Path `-Path`; A07, A08, A10-A13, A25, A26 `-Force` dropped,
ignored or defaulted on; A14-A16, A28, A29 reserved-name check weakened
or removed; A17 L2 catch narrowed; A18 stream refusal removed; A19 drive
root via GetPathRoot (killed only by Contesta's drive-root test); A23,
A24 Q2 regressions. **Survived, then killed:** A02/A03 (Test-OZOPath
opens a file for Read/Write with `-Share None`), killed in 7 and 5.1 by
Pshelly's sharing test (`Tests/Unit/Test-OZOPath.Tests.ps1:142`).
Pshelly's L1 mutant (trim and superscripts removed): 4 tests failed.
