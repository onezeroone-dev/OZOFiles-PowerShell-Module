# Status: resume here

Last handoff: 2026-12-22 (1.4.0 cycle, steps 1 and 2 of 7 done)

**Released: v1.3.0** (2026-12-18), on the PowerShell Gallery, fully signed
and verified. History of 1.2.0 and 1.3.0: [LOG.md](LOG.md) and
[DECISIONS.md](DECISIONS.md) D2-D9.

**In progress: 1.4.0** on `development`
([plan](plans/ozofiles-powershell-module-release-1-4-0-plan-1.md)). The
human settled the behaviour held since 1.2.0 on 2026-12-22 (D10): Q1, Q2,
Q3 fixed (`Test-OZOPath` on files, empty folders, `-WhatIf`); Q4 kept
(`Get-OZOFileIsLocked` keeps its documented "can't be opened for writing"
meaning, reversed the same day); Q5 opt-in `-LiteralPath`; Q6 opt-in
`-Force` (also accepts a hidden starting path); Q7 kept; Q8 OZO dropped
from `RequiredModules`; alternate data streams refused by
`Set-OZOBase64ToFile`. Contesta's earlier test follow-ups are done. The
licence switch to GPL-3.0-only is part of this release (step 3).

**Tests (2026-12-22, after step 2):** 434 passed, 0 failed, in pwsh 7.6
and Windows PowerShell 5.1 (Pshelly; the consultant's own pwsh 7 run
agreed); PSScriptAnalyzer 0 findings. Each new behaviour was red-checked
against the previous code; Pshelly's mutants are in [LOG.md](LOG.md).
Contesta has not yet audited 1.4.0.

Test command (repo root, unelevated): `pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1`
and, from Git Bash, `env -u PSModulePath powershell.exe -NoProfile -ExecutionPolicy Bypass -File '.\Tests\Invoke-UnitTests.ps1'`.

## Blocker

None.

## Next steps

1. **Commela (plan step 3):** brief a fresh Commela with Pshelly's
   "For Commela" list below. She updates the comment-based help wording,
   the `Documentation/` pages for Test-OZOPath, Get-OZODirectorySummary,
   OZODirectorySummary, Get-OZOChildWriteTime, Get-OZOFileToBase64 and
   Set-OZOBase64ToFile (`-LiteralPath`, `-Force`, removed "known issues"),
   the README (dependencies: OZO no longer required; licence; credit line
   "directed this work and remains responsible for it"), and rewrites the
   CHANGELOG 1.4.0 row (marked "Draft for Commela"), saying plainly that
   Q1, Q2 and Q8 change results. GPL-3.0-only: replace `LICENSE` and the
   module folder's copy with the unmodified
   https://www.gnu.org/licenses/gpl-3.0.txt; update the manifest
   `Copyright`, README and `.NOTES` (rules:
   `~/Git/Orchestrator/claude/knowledge/copyright-and-licensing.md`). Then
   **Lawra** checks the licence switch and credits. Rerun the suite after.
2. **PaulBlart (step 4):** review `-LiteralPath` (same refusals as
   `-Path`), the stream refusal, the probe running under `-WhatIf`, and
   the 5.1 null-item throw in `Test-OZOPath`.
3. **Contesta (step 5):** audit and official run in both editions.
4. **Callers (step 6):** the consultant runs the suites of the scripts that
   require OZOFiles against 1.4.0 (list in DECISIONS.md D10; the three
   `Test-OZOPath` callers first). No caller changes expected.
5. **Release (step 7):** `merge-release`; the human publishes with
   OZO-Publish-PowerShell 2.0.0 or later; the consultant verifies on the
   Gallery.

**For Commela (from Pshelly, 2026-12-22):** `-LiteralPath` aliases `PSPath`
and `LP`, only `LP` on Get-OZOFileIsLocked; named only, no pipeline input
(piped objects still bind to `-Path`); Set-OZOBase64ToFile's `-Path` was
always literal. `-Force` (Get-OZODirectorySummary, Get-OZOChildWriteTime,
the four-argument OZODirectorySummary constructor) includes hidden and
system items and accepts a hidden path, as `Get-Item -Force` does; without
it a hidden path is treated as missing. `Test-OZOPath` on a file held open
with no sharing returns False; a folder with only hidden items is readable;
`Get-OZOChildWriteTime` on a read-only file returns its write time (was
1970). Review the reworded help at `OZOFiles.psm1` (`.PARAMETER Force`,
`.DESCRIPTION`) and check the `\\?\` help line Contesta flagged.

## Done but unverified

- A drive root in `Set-OZOBase64ToFile` returning False isn't tested.
- Linux and macOS: Core is declared; the suite runs only on Windows.
- The 5.1 `Get-Item -LiteralPath` null result for a missing bracketed path
  may also affect the older literal-only functions (Get-OZOReparsePoint,
  Test-OZOZoneIdentifier and others); unchecked (Pshelly).
- The AST safety inventories don't cover property setters (`.Attributes`,
  `.LastWriteTime`).

## Open questions

- The human's SID and profile path stay in git history from the 1.0.0
  docs (Lawra: low exposure, don't rewrite public history).
