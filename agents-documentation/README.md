# Agent documentation: OZOFiles PowerShell Module

OZOFiles (`OZOFiles` on the PowerShell Gallery) is One Zero One's file
management module: path readability and writability checks, newest or
oldest write time under a folder, file-lock detection, Base64 conversion of
files, and an `OZODirectorySummary` class that totals size, long paths,
problem paths and the SIDs in a folder tree's ACLs.

These files carry project state between sessions. They're written for an
agent, but they're readable by the human. They're maintained by the
`handoff` skill.

## Reading order for a new session

1. [STATUS.md](STATUS.md): where things stand and what to do next. Start here.
2. [PLAN.md](PLAN.md): goals and milestones, done and pending.
3. [KNOWLEDGE.md](KNOWLEDGE.md): facts, commands, pitfalls and expertise.
4. [DECISIONS.md](DECISIONS.md): why things are the way they are.
5. [SOURCES.md](SOURCES.md): research references.
6. [LOG.md](LOG.md): session history, if you need more context.

Approved plans are kept in [plans/](plans/), named
`ozofiles-powershell-module-<subject>-plan-<variant>.md`.

## Other project docs

- [../README.md](../README.md): installation, function and class list.
- [../Documentation/](../Documentation/): one page per function, plus
  [OZODirectorySummary.md](../Documentation/OZODirectorySummary.md).
- [../CHANGELOG.md](../CHANGELOG.md): release history.
- [../OZOFiles/OZOFiles.psd1](../OZOFiles/OZOFiles.psd1): module manifest.

## Contributors

Agents who have worked on this project, with their role. Each handoff adds
anyone new. Commela builds the credits in the repo's root README from this
list, so keep it accurate and don't remove past contributors.

- Claude (consultant): onboarding setup and coordination
- Pshelly: PowerShell expert; onboarding plan, 1.2.0 fixes and Pester suite
- Commela: comments, comment-based help, README and Documentation pages (1.2.0)
- Contesta: test runs and audit (1.2.0)
- PaulBlart: security review (1.2.0)
- Lawra: licensing, notices and privacy review (1.2.0)
- 2026-12-15 (1.3.0): Pshelly wrote the six new functions, fixes and tests; PaulBlart reviewed them; Commela wrote help and pages; Contesta audited
- 2026-12-22 (1.4.0): Pshelly wrote the fixes, opt-in parameters and tests; Commela the docs and GPL-3.0-only switch; Lawra checked licence and credits; PaulBlart reviewed path handling; Contesta audited and ran the callers' suites
- 2026-12-17 (1.3.0): Pshelly added the parent-owner warning (D9); PaulBlart reviewed it; Commela reviewed its help, page and CHANGELOG row, and updated the README credits
- 2026-12-22 (1.4.0): Pshelly made the D10 fixes, `-LiteralPath`, `-Force` and Contesta's test follow-ups
- 2026-12-23: Pshelly fixed the five callers' version-pinned tests; Contesta audited them

## Project handoff rules

- **Backwards compatibility:** the module is published to the PowerShell
  Gallery. Keep every exported function, parameter, default and return
  shape (including in-band results such as `Get-OZOFileToBase64` returning
  the string "File not found"), and the public properties of
  `OZODirectorySummary`. Bug fixes that change a wrong result to a right one
  still need the human's agreement first, because callers may depend on the
  wrong result. New behaviour goes behind an opt-in parameter.
- **Tests:** once a suite exists, run it in both pwsh 7 and Windows
  PowerShell 5.1 before every handoff that changed logic, and record the
  result in STATUS.md.
