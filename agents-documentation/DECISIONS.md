# Decisions

Append-only. Newest at the bottom. To change a decision, add a new entry that
supersedes the old one, and note that in the old entry.

## D1: Work on branch `development` for onboarding (2026-12-04)

- **Decision:** onboarding work (agent documentation, then review, docs and
  tests) happens on the `development` branch.
- **Alternatives:** a dedicated agent branch per milestone.
- **Why:** decided by the human, 2026-12-04; the consultant checked the
  branch out before onboarding started.
- **Revisit if:** a milestone grows large enough to want its own branch.

## D2: Bug fixes in 1.2.0 (2026-12-08)

- **Decision:** fix, in minor version 1.2.0, the bugs whose fix changes
  behaviour only from broken to correct, each with a regression test that
  failed on 1.1.0 (characterisation commit a69f300): the
  `OZODirectorySummary` fixes (Validates, folder sizes, explicit child ACEs,
  bracketed child names, probe-free validation so empty folders validate and
  `newestChildWriteTime` isn't the time of the check); `Test-OZOPath`
  probing only with `-Writable` (results unchanged); `Get-OZOFileToBase64`
  on PSDrive paths, read-only files, folders and unreadable files;
  `Set-OZOBase64ToFile` path resolution, False for a missing folder, and
  `ShouldProcess` before any probe or write; `Process` blocks for pipeline
  input; the corrupted `.LINK`; strict mode.
- **Alternatives:** hold every changed result for the human (safer, but
  leaves crashes and wrong results no working caller can rely on).
- **Why:** consultant-approved under the human's "use good judgement",
  2026-12-08, with the rule that anything a working caller could plausibly
  rely on is held (D4). The internal callers (`OZODirectorySummary`,
  `Get-OZOFileToBase64`) were moved off `Test-OZOPath`'s held behaviour to a
  private helper, so they're fixed without changing `Test-OZOPath`'s results.
- **Revisit if:** a caller reports depending on a 1.1.0 result listed here.

## D3: Dependencies (2026-12-08)

- **Decision:** declare OZOLogger 1.1.0 (the version that added
  `Write-OZOProvider`) in `RequiredModules`; keep OZO 1.6.0 although the
  code calls none of its commands.
- **Alternatives:** drop OZO (not sure no caller relies on OZOFiles loading
  it; OZO 1.6.0 moved these functions out of OZO into OZOFiles, so older
  scripts may expect both); make OZOLogger optional with a fallback to
  `Write-Warning` (changes what's logged).
- **Why:** consultant's instruction, 2026-12-08: declare what the code
  needs; don't remove a dependency unless sure. A Module test checks that
  every external command the `.psm1` calls comes from a declared module.
- **Revisit if:** the human decides about OZO (open question in D4).

## D4: Behaviour held for the human (2026-12-08)

Characterised by tests marked "held" so nothing changes silently. Each is a
wrong or surprising result that a working caller could plausibly rely on.

- **Q1** `Test-OZOPath` on files: writable is the inverse of the truth, and a
  read-only file reads as unreadable. A caller may have negated it, or used
  plain `Test-OZOPath` as "is writable". Recommendation: fix (open the file
  to test read and write access) in a release whose CHANGELOG says so
  plainly; no known caller uses it on files.
- **Q2** `Test-OZOPath` says an empty folder isn't readable; a caller may use
  it as "has content". Recommendation: fix with Q1.
- **Q3** `Test-OZOPath -Writable -WhatIf` returns False. Recommendation: run
  the probe with `-WhatIf:$false` and document it (the OZO Lab scripts
  already pass `-WhatIf:$false`).
- **Q4** `Get-OZOFileIsLocked` returns True for a read-only file, contrary to
  its help. Recommendation: fix (open for read with no sharing) with Q1.
- **Q5** literal paths: public path parameters treat `[`/`]` as wildcards.
  Recommendation: `-LiteralPath` semantics, since `*` and `?` can't appear in
  Windows file names, so only a wildcard matching exactly one item would
  change.
- **Q6** hidden and system items are skipped by the recursive functions.
  Recommendation: an opt-in `-Force` switch, default unchanged.
- **Q7** invalid Base-64 throws instead of returning False. Recommendation:
  keep throwing (callers may catch it) and correct the help.
- **Q8** drop OZO from `RequiredModules`? Recommendation: keep until a major
  version.
