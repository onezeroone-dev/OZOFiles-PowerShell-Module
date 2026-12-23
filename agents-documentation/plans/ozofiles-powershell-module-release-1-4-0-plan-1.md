# OZOFiles PowerShell Module: 1.4.0 (variant 1)

Status: **In progress** 2026-12-22. Approved by the human the same day; steps 1 and 2 done, next is step 3 (Commela; STATUS.md).

Written by the consultant, 2026-12-22. The decisions are D10 in
[../DECISIONS.md](../DECISIONS.md).

## Goal

Settle the behaviour held since 1.2.0 (D4, D6), finish Contesta's test
follow-ups, and switch to GPL-3.0-only, without breaking any existing
caller. Version 1.4.0: fixes plus opt-in parameters.

## Steps

1. **Pshelly, fixes:** Q1, Q2 (file and empty-folder results; Q4 kept, D10), Q3
   (`-WhatIf:$false` probe), alternate data streams refused by
   `Set-OZOBase64ToFile`, OZO dropped from `RequiredModules` (Q8),
   `ModuleVersion` 1.4.0. Every fix turns a "held" test into a test that
   fails on 1.3.0 and passes now. Suite green in pwsh 7 and 5.1.
2. **Pshelly (a fresh copy), opt-in parameters and test follow-ups:**
   `-LiteralPath` on the public path functions (Q5), `-Force` on the
   recursive functions (Q6), with tests that pin the defaults unchanged;
   then Contesta's follow-ups from STATUS (M47, M10, N03, N04/N14, M05,
   B1-B4, the rename and the comment at `OZOFiles.psm1:564`).
3. **Commela:** help and Documentation pages for every change, the
   `\\?\` help line, CHANGELOG 1.4.0 (plain about Q1, Q2 and Q8),
   GPL-3.0-only wording in the README, manifest and `.NOTES`, and the
   README credit line ("directed this work and remains responsible for
   it"). `LICENSE` (and the module folder's copy) replaced with the
   unmodified https://www.gnu.org/licenses/gpl-3.0.txt. **Lawra** checks
   the licence switch and credits.
4. **PaulBlart:** the path changes (`-LiteralPath`, the stream refusal,
   the probe under `-WhatIf`).
5. **Contesta:** audit and official run, both editions.
6. **Callers:** check the three `Test-OZOPath` callers and the eight
   scripts that require OZOFiles still pass their suites against 1.4.0
   (no caller changes expected).
7. **Release:** `merge-release`; the human publishes with
   OZO-Publish-PowerShell; the consultant verifies on the Gallery.
