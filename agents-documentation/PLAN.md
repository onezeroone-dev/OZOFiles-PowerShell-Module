# Plan

## Goal

OZOFiles is well understood by the agents, its confirmed bugs are fixed
with regression tests and without breaking existing callers, its comments
and docs follow the OZO house style, and it has an automated Pester suite
that runs in pwsh 7 and Windows PowerShell 5.1 on a normal workstation.

## Milestones

Legend: `[x]` done · `[~]` in progress · `[ ]` pending · `[-]` dropped

- [~] **M1: Understand the project**: agents know what each function and the
  class do and how they fail. Onboarding docs written 2026-12-04. Plan:
  [plans/ozofiles-powershell-module-onboarding-plan-1.md](plans/ozofiles-powershell-module-onboarding-plan-1.md)
- [ ] **M2: Initial code review**: Pshelly's findings, grouped must fix /
  should fix / consider, agreed with the human (plan section B).
- [ ] **M3: Comments and documentation pass with Commela**: comments, help
  and docs pages in the house style and in step with the code (plan
  section C).
- [ ] **M4: Automated test suite**: CRITICAL, there are no tests today. A
  Pester suite using `TestDrive:` for all file work (plan section D).

## Plan variants

| Plan file | Status | Notes |
|---|---|---|
| `plans/ozofiles-powershell-module-onboarding-plan-1.md` | Selected | Onboarding plan written by Pshelly, 2026-12-04 |
