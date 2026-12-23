# Status: resume here

Last handoff: 2026-12-22 (1.4.0 released on GitHub; Gallery publish next)

**Released: v1.4.0** on GitHub, 2026-12-22:
https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/releases/tag/v1.4.0
(PR #5). **Not yet on the PowerShell Gallery**: the human publishes. 1.4.0
settled the behaviour held since 1.2.0 (D10), fixed PaulBlart's two low
findings and Contesta's two older bugs (D11), added opt-in `-LiteralPath`
and `-Force`, and switched to GPL-3.0-only. History: [LOG.md](LOG.md),
[DECISIONS.md](DECISIONS.md) D2-D11.

**Tests (2026-12-22, Contesta's official run on the released code):** 469
passed, 0 failed, in pwsh 7.6.11 and Windows PowerShell 5.1.26100;
PSScriptAnalyzer 0 findings. Her audit: 27 of 29 mutants killed, the two
survivors (A02/A03) killed by a test Pshelly then added (mutants in
[KNOWLEDGE.md](KNOWLEDGE.md)).

Test command (repo root, unelevated): `pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1`
and, from Git Bash, `env -u PSModulePath powershell.exe -NoProfile -ExecutionPolicy Bypass -File '.\Tests\Invoke-UnitTests.ps1'`.

## Blocker

None. The Gallery publish waits on the human.

## Next steps

1. **Gallery publish (the human):** publish 1.4.0 with OZO-Publish-PowerShell
   2.0.0 or later. Then the consultant verifies: `Find-Module OZOFiles
   -RequiredVersion 1.4.0`, install it in a scratch scope, check
   `Get-AuthenticodeSignature` on the installed files is Valid with
   `CN=Lievertz Andrew Hubert`, and that `RequiredModules` lists only
   OZOLogger (as for 1.3.0; see LOG.md 2026-12-18).
2. **Callers' tests (a fresh Pshelly, five other repos):** Contesta found
   28 failing tests that pin dev versions exactly (`OZO 1\.10\.0`,
   `OZOFiles 1\.3\.0`); OZO is now 1.11.0 and OZOFiles 1.4.0. Files:
   `OZO-Lab-Create-VMs/Tests/Unit/Requires.Tests.ps1`,
   `OZO-Lab-Implement-Prerequisites/Tests/Unit/Requires.Tests.ps1`,
   `OZO-Lab-Customize-ISOs/Tests/Unit/Requires.Tests.ps1`,
   `OZO-Windows-Installer-Customizer/Tests/Unit/Requires.Tests.ps1`,
   `OZO-Windows-Support-Doctor/Tests/Unit/Script.Tests.ps1` (5.1 only).
   Prefer a sturdier check (module base path plus at least the `#Requires`
   minimum, or the version read from the dev manifest). With only the
   versions changed, all five passed in both editions (Contesta, throwaway
   copies). Each repo is its own software project: commit per its rules.
3. **Callers' Gallery pins, after step 1 (the human decides):** OZO-Lab's
   `Builds/Windows Server/OZO AD Lab/oobesystem-synchronous.ps1:30` installs
   OZOFiles 1.3.0 pinned; the scripts' `#Requires` minimums stay valid.
4. **OZO Lab VMs:** check L1's premise on Windows 10 and Server, that
   `C:\dir\COM1`/`LPT1` map to devices in pwsh 7 there (only NUL does on
   Windows 11 build 26300). The refusal is in place either way.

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

## Open questions

- Pin the manifest `LicenseUri` to the release tag (`blob/v1.4.0/LICENSE`)
  rather than `main`, house-wide? (Lawra: optional; older Gallery pages now
  show GPL-3 text, low exposure.)
- The human's SID and profile path stay in git history from the 1.0.0
  docs (Lawra: low exposure, don't rewrite public history).
