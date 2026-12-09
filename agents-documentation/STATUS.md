# Status: resume here

Last handoff: 2026-12-08

OZOFiles **1.2.0** is ready for release on `development`. Pshelly built a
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

None. merge-release waits for the human's go-ahead.

## Next steps

1. **Ask the human:** "OK to run merge-release for OZOFiles v1.2.0?" and the
   questions below. The human signs (Sectigo; first Sectigo-signed
   version) and publishes.
2. **Test follow-ups (Pshelly), not blocking** (Contesta's final audit; her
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
- Drop-box folders now report writable (D6, was False with a leftover file):
  confirm.
- The human's SID and profile path stay in git history from the 1.0.0
  docs (Lawra: low exposure, don't rewrite public history).
