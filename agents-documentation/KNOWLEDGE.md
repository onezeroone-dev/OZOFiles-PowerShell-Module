# Knowledge

Labels: **Verified** (observed or tested, with evidence) · **Inferred**
(reasoned, not tested) · **Hypothesis** (to be tested)

## Environment and commands

- **Tests:** none exist. There is no `Tests/` folder and no test script.
  **Verified** (2026-12-04). The proposed command, once the suite exists, is
  in the onboarding plan, section D.
- **Static checks:** `Invoke-ScriptAnalyzer -Path . -Recurse -Severity
  Warning,Error` (no settings file in the repo). **Verified** (2026-12-04,
  PSScriptAnalyzer 1.25.0): 5 warnings, all
  PSUseProcessBlockForPipelineCommand (pipeline parameters without a
  `Process` block).
- **How the onboarding probes were run:** import the repo manifest by path
  in a child `pwsh -NoProfile` and `powershell.exe -NoProfile`, work only in
  a new folder under `[IO.Path]::GetTempPath()`, and delete it afterwards.
  **Verified**.

## Architecture and key facts

- One script module, `OZOFiles/OZOFiles.psm1`, manifest version 1.1.0,
  `PowerShellVersion = '5.1'`, explicit `FunctionsToExport` (6 functions),
  `VariablesToExport = '*'`. Exports: Get-OZOChildWriteTime,
  Get-OZODirectorySummary, Get-OZOFileIsLocked, Get-OZOFileToBase64,
  Set-OZOBase64ToFile, Test-OZOPath. Class: `OZODirectorySummary`.
  **Verified** (read 2026-12-04).
- `RequiredModules` declares `OZO` 1.6.0, but nothing in the module calls an
  OZO function. `OZODirectorySummary.ValidateEnvironment()` calls
  `Write-OZOProvider`, which comes from OZOLogger and isn't declared.
  **Verified** by reading; what happens without OZOLogger installed is
  **Inferred** (a command-not-found error inside the class constructor).
- `Get-OZOChildWriteTime`, `Get-OZOFileToBase64`, `Set-OZOBase64ToFile` and
  `Test-OZOPath` declare `SupportsShouldProcess` but never call
  `$PSCmdlet.ShouldProcess`. **Verified** by reading.

## Pitfalls and fixes

All of these were observed on 2026-12-04 in both pwsh 7 and Windows
PowerShell 5.1.26100, using the repo copy of the module. None is fixed yet.

- **`Test-OZOPath` file results are inverted for writability.** A normal
  file returns Readable True, Writable **False**; a read-only file returns
  Readable **False**, Writable **True**. Cause: `$isReadable = -Not
  $Item.IsReadOnly; $isWritable = $Item.IsReadOnly`. **Verified**.
- **`Test-OZOPath` says an empty folder isn't readable**, because
  readability is `[Boolean](Get-ChildItem ...)`. **Verified**.
- **`Get-OZOFileIsLocked` returns True for a read-only file** (opening it
  for write fails), although the help says read-only files return False.
  **Verified**.
- **`Get-OZODirectorySummary` on a missing path returns `Validates` =
  True.** The constructor's `$this.Validates -eq $false` is a comparison,
  not an assignment. **Verified**.
- **`Set-OZOBase64ToFile -Path 'name.txt'` (no folder part) writes nothing
  and returns nothing,** with a parameter-binding error from `Test-OZOPath`
  on an empty string. **Verified**. Also, a relative path is passed straight
  to `[System.IO.File]::WriteAllBytes`, which resolves it against the
  process directory, not the PowerShell location. **Inferred**.
- **`-WhatIf` on `Set-OZOBase64ToFile` happens not to write,** only because
  the writability probe's `New-Item` honours `-WhatIf` and the probe then
  fails; the function returns nothing. Safe by accident, not by design.
  **Verified** (no file created).
- **Explicit ACEs on child items are probably never collected** by
  `OZODirectorySummary`: `Get-Acl | Where-Object {$_.IsInherited -eq
  $false}` filters the ACL object, which has no `IsInherited` property, so
  nothing passes. **Inferred**; write a test with an explicit ACE on a
  child file.
- **Only the last pipeline item is processed** by functions that take
  pipeline input without a `Process` block (`Test-OZOPath`,
  `Get-OZOFileToBase64`, `Set-OZOBase64ToFile`, `Get-OZOFileIsLocked`).
  **Inferred** from PSScriptAnalyzer and the same pattern verified in
  OZOStrings.

## Hypotheses to test

- `Get-OZOChildWriteTime -Oldest` on an empty folder returns the current
  time, and on an invalid path returns 1970-01-01. **Hypothesis**: confirm
  and decide whether the docs or the code should change.
