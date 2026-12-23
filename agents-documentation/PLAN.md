# Plan

## Goal

OZOFiles is well understood by the agents, its confirmed bugs are fixed
with regression tests and without breaking existing callers, its comments
and docs follow the OZO house style, and it has an automated Pester suite
that runs in pwsh 7 and Windows PowerShell 5.1 on a normal workstation.

## Milestones

Legend: `[x]` done · `[~]` in progress · `[ ]` pending · `[-]` dropped

- [x] **M1: Understand the project** (2026-12-08): every function's and
  the class's behaviour is pinned by tests; KNOWLEDGE.md. Plan:
  [plans/ozofiles-powershell-module-onboarding-plan-1.md](plans/ozofiles-powershell-module-onboarding-plan-1.md)
- [x] **M2: Initial code review** (2026-12-08): bugs fixed under the
  consultant's broken-to-correct rule (D2, D5, D6), dependencies declared
  (D3), behaviour changes held for the human (D4); PaulBlart reviewed.
- [x] **M3: Comments and documentation pass with Commela** (2026-12-08):
  help, Documentation pages, README, Verified-Upgrade page; Lawra passed.
- [x] **M4: Automated test suite** (2026-12-08): 165 Pester tests on
  TestDrive with guard mocks; Contesta Green and sound, releasable.
- [x] **M5: Release 1.2.0** (2026-12-08): merged and released on GitHub;
  on the PowerShell Gallery, fully signed, verified by the consultant.
- [x] **M6: Test follow-ups** from Contesta's final audit (2026-12-22, in M7
  step 2; each survivor killed when replayed, LOG.md).
- [x] **M7: Release 1.4.0** (2026-12-22): the held behaviour settled (D10),
  review fixes (D11), GPL-3.0-only; released on GitHub, Gallery publish pending. Plan:
  [plans/ozofiles-powershell-module-release-1-4-0-plan-1.md](plans/ozofiles-powershell-module-release-1-4-0-plan-1.md)

## Plan variants

| Plan file | Status | Notes |
|---|---|---|
| `plans/ozofiles-powershell-module-onboarding-plan-1.md` | Done 2026-12-08 | Onboarding plan written by Pshelly, 2026-12-04 |
| `plans/ozofiles-powershell-module-release-1-4-0-plan-1.md` | Done 2026-12-22 (Gallery publish by the human pending) | 1.4.0: D10 and the test follow-ups |
