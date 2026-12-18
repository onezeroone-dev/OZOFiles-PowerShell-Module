# Status: resume here

Last handoff: 2026-12-08 (release closed out)

**Released: v1.3.0** (2026-12-18, PR #4, merge `6af0201`, https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/releases/tag/v1.3.0),
consolidation Phase 4. **On the PowerShell Gallery, fully signed** (the human
published it with OZO-Publish-PowerShell 2.0.1). Verified 2026-12-18 by the
consultant: the tool's `-VerifyOnly` (Verified) and the independent
Verified-Upgrade check on a fresh `Save-Module` (every `.psd1`/`.psm1` signed
by Sectigo `19427FB7...529D`; every row Pass).
The notes below on v1.2.0 are history.

**Released: v1.2.0** (2026-12-08, merge `308cd58`,
https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/releases/tag/v1.2.0).
On the PowerShell Gallery, fully signed (the human published it with
OZO-Publish-PowerShell 2.0.0). Verified 2026-12-08 by the consultant: the
tool's `-VerifyOnly` (Verified) and the independent Verified-Upgrade check
on a fresh `Save-Module` (OZOFiles 1.2.0, OZO 1.9.1, OZOLogger 1.2.1: every
`.psd1`/`.psm1` signed by Sectigo `19427FB7...529D`, timestamped; 0
failures).

OZOFiles **1.2.0** history: Pshelly built a
Pester suite on `TestDrive:` (guard mocks refuse any write outside it) and
fixed the verified bugs under the consultant's broken-to-correct rule (D2,
D5, D6): `Test-OZOPath` wrote its probe file without `-Writable`, folder
sizes, explicit ACEs, bracketed names, Base64 paths, ALL APPLICATION
PACKAGES ACLs, a false True after a failed write; after PaulBlart's review
the probe uses DeleteOnClose (no second path resolution) and
`Set-OZOBase64ToFile` writes only to rooted FileSystem paths. OZOLogger is
now a declared dependency (D3). Behaviour changes for working input are
held (D4). Commela did the docs and the Verified-Upgrade page; Lawra passed
the notices and privacy wording. Contesta's final run: **Green and sound,
releasable**, 165 passed, exit 0, in pwsh 7.6.10 and 5.1.26100.

Test command (repo root, unelevated): `pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1`
and `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tests\Invoke-UnitTests.ps1`.

## Blocker

None.

## Development cycle 1.3.0 (open on `development`, 2026-12-15)

Part of the Orchestrator function consolidation (`~/Git/Orchestrator/claude/plans/orchestrator-function-consolidation-plan-1.md`). Six new functions: `Test-OZOZoneIdentifier`, `New-OZOAdminOnlyDirectorySecurity`, `New-OZODirectoryWithSecurity`, `Test-OZOAdminOnlyAcl`, `Get-OZOAclWriter`, `Get-OZOReparsePoint`; `Set-OZOBase64ToFile` now refuses `//?/` and `//./` device paths. Pshelly wrote them; PaulBlart reviewed (0 critical/high; 2 medium and 4 low fixed; [plans/security-review-consolidation.md](plans/security-review-consolidation.md)); Commela wrote the docs; Contesta: Green and sound, 315 passed in pwsh 7.6.11 and 5.1; Pshelly then added the T11 access-denied test (317 passed in both). Caller notes for Phase 2: [plans/consolidation-notes.md](plans/consolidation-notes.md). **Phase 4 addition (2026-12-17, D9):** `New-OZODirectoryWithSecurity` warns (still creates) when the nearest existing parent isn't owned by Administrators, SYSTEM, TrustedInstaller or the running account, or its owner can't be read (the human's decision on PaulBlart's Low); Pshelly, 336 passed in pwsh 7.6.11 and 5.1, callers' suites unchanged and green. Waits for the publication party (the human publishes); before it, Contesta re-runs the suite.

## Next steps

1. **Test follow-ups (Pshelly), not blocking** (Contesta's final audit; her
   mutants in [KNOWLEDGE.md](KNOWLEDGE.md)): `OZODirectorySummary.Tests.ps1:210-225`
   assert `problemPaths` empty and no hidden file in `longPaths` (M47);
   folder's own duplicate SID (M10); Cert:-drive test for the FileSystem
   provider check (N03); isolate the device-path test by mocking
   `Test-OZOPath` True and asserting no write (N04, N14); a child named `x[`
   (M05); AST safety inventories also fail on redirection, `using
   namespace`, System.IO type casts and Activator (B1-B4); rename
   `Test-OZOPath.Tests.ps1:89-94`; comment at `OZOFiles.psm1:564` (New-Item
   wording); help at `:480` lacks a backslash in `\\?\` and `\\.\`
   (Commela). Then Contesta reruns.

## Done but unverified

- A path with no folder (a drive root) returning False in
  `Set-OZOBase64ToFile` isn't tested.
- Linux and macOS: Core is declared, the suite runs only on Windows.

## Open questions (D4, D6)

- Q1/Q2 `Test-OZOPath` on files (inverted writability; read-only file
  unreadable) and empty folders: fix with a CHANGELOG note? (Pshelly: yes.)
- Q3 `-Writable -WhatIf` returns False; Q4 `Get-OZOFileIsLocked` True for a
  read-only file; Q5 `-LiteralPath` for public paths; Q6 opt-in `-Force`
  (hidden items); Q7 invalid Base64 throws vs. help; Q8 drop the unused OZO
  dependency at the next major.
- Alternate data streams: pwsh 7 writes the stream, 5.1 refuses. Refuse a
  `:` after the drive letter in both? (Pshelly recommends.)
- The human's SID and profile path stay in git history from the 1.0.0
  docs (Lawra: low exposure, don't rewrite public history).
