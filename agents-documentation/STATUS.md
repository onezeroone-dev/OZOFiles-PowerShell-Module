# Status: resume here

Last handoff: 2026-12-04

The project is in **onboarding**. Agents had not worked on it before
2026-12-04. Pshelly read the module, manifest and docs, ran
PSScriptAnalyzer, and probed several functions in temporary folders. Those
probes confirmed real bugs (see
[KNOWLEDGE.md](KNOWLEDGE.md#pitfalls-and-fixes)). The repo has **no
automated tests**, which is a critical gap. No code or project docs have
been changed.

## Blocker

None.

## Next steps

1. Read the onboarding plan,
   [plans/ozofiles-powershell-module-onboarding-plan-1.md](plans/ozofiles-powershell-module-onboarding-plan-1.md),
   and confirm its scope with the human, including the order of M2 and M4
   (the plan suggests writing characterisation tests before fixing bugs).
2. Do milestone M2 (initial code review), plan section B. Start from the
   verified bugs in KNOWLEDGE.md; report must fix / should fix / consider to
   the human before changing code.
3. Do milestone M4 (Pester suite), plan section D. It is CRITICAL.
4. Do milestone M3 with Commela, plan section C.

## Done but unverified

- Nothing. No code changed.

## Open questions

- The manifest requires the `OZO` module but the code doesn't call it, and
  the code calls `Write-OZOProvider` (from OZOLogger), which isn't declared.
  Was OZOLogger meant to be the dependency?
- Several functions return wrong answers today (for example `Test-OZOPath`
  on a writable file). Should fixes ship as plain bug fixes in a minor
  release, or does the human want to treat any changed result as breaking?
