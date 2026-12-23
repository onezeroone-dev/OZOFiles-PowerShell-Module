# OZOFiles PowerShell Module: onboarding plan (variant 1)

Status: **Done** 2026-12-08. M1 to M5 finished; the test follow-ups are in STATUS.md step 2.

Written by Pshelly, 2026-12-04.

The module is published to the PowerShell Gallery, so **backwards
compatibility is a hard constraint**: keep function and parameter names,
defaults and return shapes; put new behaviour behind opt-in parameters; and
take any fix that changes a result callers might rely on to the human first.

## A. Read and understand the project (M1)

Done in onboarding on 2026-12-04, recorded in
[../KNOWLEDGE.md](../KNOWLEDGE.md). To refresh it:

1. Read `README.md`, `CHANGELOG.md`, `OZOFiles/OZOFiles.psd1` and
   `OZOFiles/OZOFiles.psm1`.
2. Skim `Documentation/`.
3. Re-run the probes described in KNOWLEDGE.md if behaviour is in doubt
   (temp folders only).

## B. Initial code review (M2, Pshelly)

**Scope:** `OZOFiles/OZOFiles.psm1` and `OZOFiles/OZOFiles.psd1`.

**Checks:** PSScriptAnalyzer at Warning and Error (add a settings file like
OZOTaskScheduler's); 5.1 and 7 behaviour (the module is Windows-only in
practice because of ACLs and SIDs: decide whether to declare that);
`ShouldProcess` use; error handling; pipeline `Process` blocks; literal vs
wildcard paths (`-LiteralPath`); `Set-StrictMode`.

**Public API to protect:** the 6 exported functions with their parameters
and return values, and the public properties of `OZODirectorySummary`
(`Validates`, `newestChildWriteTime`, `longLength`, `totalSizeBytes`, `Path`,
`longPaths`, `problemPaths`, `objectSIDs`).

**Must fix candidates already verified** (details in KNOWLEDGE.md):

- `Test-OZOPath` inverted writability for files, and empty folders reported
  unreadable.
- `OZODirectorySummary` constructor never sets `Validates` to False.
- `Set-OZOBase64ToFile` fails silently on a bare file name, and resolves
  relative paths against the process directory; declares
  `SupportsShouldProcess` but never asks (`-WhatIf` works only by accident).
- `Get-OZOFileIsLocked` reports read-only files as locked, contrary to its
  help.
- Manifest: `Write-OZOProvider` (OZOLogger) used but not declared; `OZO`
  declared but unused. Dropping `OZO` from `RequiredModules` is safe only if
  no caller relies on OZOFiles importing it; check with the human.

**Should fix / consider candidates:** `Process` blocks for pipeline input
(PSScriptAnalyzer); `SupportsShouldProcess` removed from read-only
functions or honoured properly; child-ACE collection in
`OZODirectorySummary` (inferred bug); `Get-ChildItem -Recurse` without
`-Force` skips hidden items and its access-denied errors aren't recorded as
problem paths; `VariablesToExport = '*'` should be `@()`; the `Oldest`
parameter's HelpMessage is copied from another function ("Include
punctuation and spacing").

**Output:** a findings list grouped **must fix / should fix / consider**,
each with `path:line`, why, and the fix, sent to the human before changes.

## C. Comments and documentation pass (M3, with Commela)

- Comments in the OZOTaskScheduler house style; real `.SYNOPSIS` text in
  place of "See description."; `.OUTPUTS` on every function.
- Docs pages and help must describe the behaviour after the M2 fixes.
- The README links `Documentation/Set-OZOBase64tofile.md` but the file is
  `Set-OZOBase64ToFile.md`; GitHub paths are case-sensitive, so the link is
  probably broken.
- Add the README credits section from the Contributors list.

## D. Automated test suite (M4): CRITICAL

There are **no automated tests**. Under the global testing standard that is
a critical gap, and it should be closed before the M2 fixes land, so each
fix comes with a test that fails on the old code.

Proposed Pester 5 suite, modelled on OZOTaskScheduler:

- `Tests/Invoke-UnitTests.ps1`: imports Pester 5.5+ explicitly, runs in
  `pwsh` and `powershell.exe` 5.1, exits with the failure count. Command to
  document in README and KNOWLEDGE.md:
  `pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1` and
  `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tests\Invoke-UnitTests.ps1`.
- All file work in Pester's `TestDrive:` (files, read-only files, empty and
  nested folders, long paths, a file held open with `FileShare.None` for the
  lock test, a child file with an explicit ACE for the SID test).
- Mock `Write-OZOProvider` (`Mock -ModuleName OZOFiles`) so no events are
  written; provide a stub if OZOLogger isn't installed.
- `Tests/Unit/Module.Tests.ps1`: manifest exports match the code, and
  declared dependencies match the commands actually called.
- `Tests/Unit/Regression.Tests.ps1`: one `Describe` per M2 fix.
- Pitfall to remember from OZOTaskScheduler: in 5.1, import a module with
  classes only once per session, or class methods won't see mocks.

## Teammates

- **Commela:** section C.
- **Lawra:** before the next Gallery release, a quick licence and
  attribution check (GPL 2.0; the README thanks the human's employer).
- **Contesta:** once the suite is meant to be complete.
