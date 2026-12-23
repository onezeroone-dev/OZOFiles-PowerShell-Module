# Status: resume here

Last handoff: 2026-12-23 (1.4.0 on the Gallery and verified; callers' tests fixed)

**Released: v1.4.0**, on GitHub (2026-12-22, PR #5,
https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/releases/tag/v1.4.0)
and on the **PowerShell Gallery, verified 2026-12-23** (published 2026-12-23
05:06 UTC by the human). 1.4.0 settled the behaviour held since 1.2.0 (D10),
fixed PaulBlart's two low findings and Contesta's two older bugs (D11), added
opt-in `-LiteralPath` and `-Force`, and switched to GPL-3.0-only. The five
callers' version-pinned tests are fixed (see LOG.md 2026-12-23). History:
[LOG.md](LOG.md), [DECISIONS.md](DECISIONS.md) D2-D11.

**Gallery check (2026-12-23, the consultant):** `Find-Module OZOFiles
-RequiredVersion 1.4.0` found it; dependency OZOLogger 1.1.0 only (manifest
`RequiredModules` the same); `Save-Module` into a scratch folder:
`OZOFiles.psd1` and `OZOFiles.psm1` signed **Valid**,
`CN=Lievertz Andrew Hubert, O=Lievertz Andrew Hubert, S=Colorado, C=US`,
timestamped; imports in a clean pwsh 7 and exports its 12 commands. Scratch
folder removed.

**Tests (2026-12-22, Contesta's official run on the released code):** 469
passed, 0 failed, in pwsh 7.6.11 and Windows PowerShell 5.1.26100;
PSScriptAnalyzer 0 findings (mutants in [KNOWLEDGE.md](KNOWLEDGE.md)).

Test command (repo root, unelevated): `pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1`
and, from Git Bash, `env -u PSModulePath powershell.exe -NoProfile -ExecutionPolicy Bypass -File '.\Tests\Invoke-UnitTests.ps1'`.

## Blocker

None. 1.4.0 is finished; the steps below are follow-ups.

## Next steps

1. **Callers' Gallery pins:** the human chose (2026-12-23) to move OZO-Lab's
   AD lab pin to 1.4.0; done on OZO-Lab `development`, static tests green;
   the build test and release are tracked in OZO-Lab's STATUS, step 0. The callers' `#Requires`
   minimums (OZOFiles 1.3.0) stay valid and need no change.
2. **OZO Lab VMs:** check L1's premise on Windows 10 and Server, that
   `C:\dir\COM1`/`LPT1` map to devices in pwsh 7 there (only NUL does on
   Windows 11 build 26300). The refusal is in place either way.
3. **To-do, not now (the human, 2026-12-23; do it the next time a caller
   is touched; idea from Contesta, 2026-12-23):** the five callers
   still hard-code their `#Requires` minimums (OZO 1.10.0, OZOFiles 1.3.0)
   in about 4-5 tests each (RQ3/RQ4 data, support-file guards, Script/File
   tests), by design. A fresh Pshelly could derive them from the script's
   AST, so raising a minimum touches only `#Requires`. Not urgent.
4. **Next OZOFiles cycle, when there is one:** Contesta's property-setter
   inventory idea (LOG.md 2026-12-22) and the open questions below.

## Done but unverified

- Linux and macOS: Core is declared; the suite runs only on Windows.
- Directory symlinks under `-Force` recursion (needs elevation; junctions
  verified not followed, PaulBlart).
- DeleteOnClose of the `Test-OZOPath -Writable` probe on WebDAV or NFS
  shares (PaulBlart, from memory).
- The AST safety inventories don't cover property setters (`.Attributes`,
  `.LastWriteTime`); Contesta's suggested design is in LOG.md 2026-12-22.
- Two caller suites (OZO-AD-Manage-Delegations, OZO-AD-Windows-Enumerate-
  Directory-Users) fake OZOFiles entirely, so their green runs say nothing
  about 1.4.0.
- On `ZA-XPS-8940`, Windows PowerShell's all-users module folder holds
  OZOFiles 1.3.0, not 1.4.0 (Contesta, 2026-12-23); no test depends on it.

## Open questions

- Pin the manifest `LicenseUri` to the release tag (`blob/v1.4.0/LICENSE`)
  rather than `main`, house-wide? (Lawra: optional; the 1.4.0 Gallery page
  links `blob/main/LICENSE`, low exposure.)
- The human's SID and profile path stay in git history from the 1.0.0
  docs (Lawra: low exposure, don't rewrite public history).
