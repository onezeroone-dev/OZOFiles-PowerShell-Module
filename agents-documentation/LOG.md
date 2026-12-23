# Session log

Newest first. Use 3–6 lines per session.

## 2026-12-23 (Gallery verified; callers' tests fixed)

Agents: the consultant, Pshelly (callers' tests), Contesta (audit and official run of the callers' suites).
- The human published 1.4.0 to the Gallery; the consultant verified it (STATUS: Find-Module, scratch Save-Module, both files Valid and timestamped by CN=Lievertz Andrew Hubert, RequiredModules OZOLogger 1.1.0 only, clean import, 12 commands).
- Pshelly replaced the 28 exact pins (`OZO 1\.10\.0`, `OZOFiles 1\.3\.0`) in the five callers' `#Requires` tests: version read from the dev manifests, minimum from the script's `#Requires`, path check kept. Each repo's LOG has the detail. Contesta: green and sound, 9 runs exit 0.
- New general rule 4 in Orchestrator `claude/knowledge/automated-testing.md` (the human approved): no exact dependency version pins in caller tests.

## 2026-12-22 (1.4.0 steps 3-7, release v1.4.0)

Agents: the consultant, Commela (three wording jobs), Lawra, PaulBlart, Pshelly (two jobs), Contesta (two jobs).
- Step 3: Commela's docs and GPL-3.0-only switch (www.gnu.org unreachable; text from GNU's ftp tarball, sha256 3972dc97...986 when LF); Lawra: all OK, history-variant credit right. Licence tests updated by the consultant.
- Step 4: PaulBlart clean on all five points; L1 (device names) and L2 (unresolvable path throws) low, pre-1.3.0; the human chose to fix both (D11); Pshelly did, 28 tests, 18 red on old code.
- Step 5: Contesta 464 green, 27/29 mutants killed; found two older bugs (5.1 Test-OZOZoneIdentifier, Test-OZOPath provider probe); the human chose to fix both (D11); Pshelly did, plus the A02/A03 sharing test. Final run 469 in both editions. Unfinished idea: extend `Get-OZOTestBypassConstruct` (Module.Tests.ps1:22-68) to flag assignments to `Attributes|LastWriteTime*|CreationTime*|LastAccessTime*|IsReadOnly` members.
- Step 6: callers unbroken by 1.4.0; 28 version-pinned assertions fail in five callers (STATUS step 2).
- Step 7: PR #5 squash-merged (7bc74e6); release https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/releases/tag/v1.4.0; development rebuilt. Gallery publish pending.

## 2026-12-22 (1.4.0 steps 1 and 2)

Agents: the consultant, Pshelly (three jobs).
- The human settled Q1-Q8 and ADS (D10); Q4 reversed to "kept" after the 1.3.0 help was found to document it.
- Step 1: Test-OZOPath file/empty-folder/-WhatIf fixes, ADS refused, OZO dropped; 351 in both editions, 17 tests red on 1.3.0.
- Step 2: opt-in -LiteralPath and -Force (hidden start path too), Contesta's follow-ups; 434 in both editions, 50+5 red on the previous code. Pshelly's mutants, all killed: MA1-MA8 (literal branches using -Path; MA3 5.1 null-item throw), MB1-MB6 (Force dropped or forced), M10, M05, N03, N04 (UNC rows).
- Next: Commela (docs, CHANGELOG, GPL-3.0-only), Lawra, PaulBlart, Contesta, callers, release.

## 2026-12-19 (README credit: Claude only)

Agents: the consultant, Commela (README edit), Lawra (wording review).
- Acknowledgements in the root README now credits Claude (Anthropic) and Claude Code only,
  not individual agents (the human's decision; wording rules in Orchestrator
  `claude/agents/commela.md`). Contributors below stays the internal record.
- Documentation only; no tests run. Before a release, check the credit's versions
  ("Version N was" versus "and later") still match.

## 2026-12-18 (release v1.3.0, consolidation Phase 4)

- Agents: consultant (merge-release, the human approved the drafts).
- Squash-merged `development` into `main` (PR #4, merge `6af0201`); release v1.3.0: https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/releases/tag/v1.3.0.
- `development` rebuilt from `main`. Next: the human publishes to the Gallery with OZO-Publish-PowerShell 2.0.1, then the consultant verifies (`-VerifyOnly` and the Verified-Upgrade check).

## 2026-12-17 (Pshelly: hollow D9 test fixed; F5 killed)

- Agents: Pshelly. Test only; `OZOFiles/OZOFiles.psm1` not changed.
- `Tests/Unit/New-OZODirectoryWithSecurity.Tests.ps1:317` now captures the error (`Should -Throw -PassThru`) and asserts the message names the owner and is `-Not -BeLike "*can't be read*"`.
- **F5 killed:** in a copy outside the repo with the owner `If` moved inside the inner `Try`, a fresh pwsh 7 run of that test fails at the new `-Not -BeLike` line (message "The owner of '...' can't be read (... is owned by ...)").
- Suite on the real code: 336 passed, 0 failed, 0 skipped in pwsh 7.6.11 and 5.1.26100 (Pester 6.2.0); PSScriptAnalyzer 0 findings.

## 2026-12-17 (Contesta: pre-publication re-run of 1.3.0 at `ac4b583`; green, one hollow claim)

- Agents: Contesta. Code and tests not edited.
- Official run, unelevated, the documented commands from the repo root: **336 passed on Windows PowerShell 5.1.26100.10248 and PowerShell 7.6.11** (Pester 6.2.0, Windows 11 10.0.26300), exit 0, none skipped. Includes T11's access-denied test and D9's 19 tests.
- D9 mutants (`742efdd`; copy outside the repo, fresh pwsh 7 per mutant, `New-OZODirectoryWithSecurity.Tests.ps1`, control 53/53): **F1** TrustedInstaller not exempt, killed; **F2** running account not exempt, killed; **F3** owner check after creation, killed; **F4** owner check before the link check, killed; **F6** no "can't be read" warning, killed; **F7** owner read from the new path instead of the parent, killed; **F5 survived**: the owner `If` moved inside the inner `Try`, so a `-WarningAction Stop` lands in its `Catch` and is reported as "The owner of ... can't be read (... is owned by ...)".
- **Hollow** (Pshelly): `Tests/Unit/New-OZODirectoryWithSecurity.Tests.ps1:317` claims "with the owner warning and not the can't-be-read one", but `-ExpectedMessage "*'<parent>' is owned by*"` also matches the can't-be-read message, which quotes the caught warning. Capture the error (`Should -Throw -PassThru`) and also assert its message is `-Not -BeLike "*can't be read*"`; F5 should then die. Not a code defect: the shipped code reports correctly.
- Note: `:323` also checks the psm1's text for the TrustedInstaller SID; harmless, the behavioural row catches F1.

## 2026-12-17 (1.3.0, Phase 4: parent-owner warning)

- Agents: Pshelly
- The human decided to warn on PaulBlart's out-of-scope Low (Prerequisites review `e2170d0`). `New-OZODirectoryWithSecurity` now warns, and still creates the folder, when the nearest existing parent's owner isn't Administrators, SYSTEM, TrustedInstaller or the running account, or can't be read (D9). Private seam `Get-OZOFilesOwnerSid`; `Write-Warning` added to the test suite's read-only command list.
- 19 new tests (15 failed first on the old code; 2 are pins, the real-owner read and the TrustedInstaller SID check). Suite: 336 passed, 0 failed, 0 skipped, in pwsh 7.6.11 and 5.1.26100 (runner exit 0); PSScriptAnalyzer clean.
- Callers' suites green without changes: Create-VMs 381, Customize-ISOs 403, Implement-Prerequisites 492 (also `-NonInteractive`), Installer-Customizer 122 (5.1 and 7 each), Support-Doctor 198 (5.1). None of them produced the warning.

## 2026-12-15 (1.3.0 development, function consolidation)

- Agents: consultant, Pshelly, PaulBlart, Commela, Contesta
- Added six ACL, link and download-mark functions from the OZO Lab scripts and Installer-Customizer; version 1.3.0 on `development`.
- PaulBlart: 0 critical/high, 2 medium and 4 low, all fixed except #5 (a Lab-Customize-ISOs change, Phase 2) and #9 (a question for the human); `Set-OZOBase64ToFile` device-path gap fixed too.
- Contesta: Green and sound at 315 per edition (mutants T00-T40 in KNOWLEDGE.md); Pshelly then killed T11 with a real access-denied test (317 per edition).

## 2026-12-08 (release 1.2.0)

- Agents: consultant
- Working-tree line endings fixed (8 files LF or mixed on disk; index already LF; re-checked out as CRLF, nothing to commit).
- The human confirmed the drop-box behaviour change (D7). merge-release: PR #3 squash-merged as `308cd58`; release v1.2.0 at https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/releases/tag/v1.2.0. `development` rebuilt from `main`. The human published 1.2.0 to the Gallery; the consultant verified it (`-VerifyOnly`: Verified; Verified-Upgrade check with dependencies: 0 failures).

## 2026-12-08 (night, docs only)

- Agents: consultant
- `Documentation/Verified-Upgrade.md` updated from the shared copy (`~/Git/Orchestrator/claude/knowledge/verified-module-upgrade-public.md`): it now also pins OZO 1.9.0's unsigned `OZO.psd1` (SHA-256 6E8CCD72...663E). OZO 1.9.1, OZOLogger 1.2.1 and OZOAD 1.1.1 were republished fully signed the same night (OZO-Publish-PowerShell's LOG). Docs only; no test run needed. This repo's next merge-release publishes with OZO-Publish-PowerShell 2.0.0.

## 2026-12-08

- Agents: consultant, Pshelly, Commela, Lawra, PaulBlart, Contesta
- Pshelly: Pester suite on TestDrive with guard mocks; 1.2.0 fixes (probe
  wrote without -Writable, folder sizes, ACEs, bracket names, Base64 paths),
  OZOLogger declared, licence notices, UTF-8 manifest.
- Commela's docs pass found two more bugs (D5); PaulBlart (no critical/high)
  and Contesta's audit led to D6: DeleteOnClose probe, FileSystem-only
  writes, a test guard that a relative path had escaped. Lawra passed.
- Final: Contesta Green and sound, 165 passed in both editions; releasable.

## 2026-12-04

- Agents: consultant, Pshelly
- Onboarding: Pshelly read the module and docs, ran PSScriptAnalyzer (5
  warnings, missing `Process` blocks) and probed functions in temp folders
  in pwsh 7 and 5.1, confirming several bugs (KNOWLEDGE.md). No tests exist.
- Created `agents-documentation/` and the onboarding plan; added the agent
  documentation pointer to the repo-root `CLAUDE.md`. No code or project
  docs changed.
