# Session log

Newest first. Use 3–6 lines per session.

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
