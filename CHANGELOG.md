# OZOFiles PowerShell Module Change Log

## Upgrading from version 1.1.0 or earlier
The next release after version 1.1.0 will be signed with a new code-signing certificate, `CN=Lievertz Andrew Hubert` (issued by Sectigo). Version 1.1.0 and earlier were signed with `CN=Andrew Lievertz` (issued by SSL.com); that certificate expired on 2025-11-16, but its signatures stay valid through their timestamps. Because the publisher changed, `Install-Module` and `Update-Module` refuse to replace an installed version 1.1.0 or earlier: the error says the new version "is not catalog signed" and suggests `-SkipPublisherCheck`. This is PowerShellGet's guard against another publisher taking over a module, and it applies to the module's dependencies in the same way.

To upgrade, either uninstall the older versions first:

```powershell
Uninstall-Module -Name OZOFiles -AllVersions
Install-Module -Name OZOFiles
```

Or check the new version's signature first, and then install it with the publisher check skipped:

```powershell
Save-Module -Name OZOFiles -Path "$env:TEMP\OZOFiles-Check"
Get-ChildItem -Path "$env:TEMP\OZOFiles-Check\OZOFiles" -Filter '*.psm1' -Recurse | Get-AuthenticodeSignature | Format-List -Property Status, SignerCertificate
Install-Module -Name OZOFiles -SkipPublisherCheck
```

Skip the check only when the `Status` is `Valid` and the signer is `CN=Lievertz Andrew Hubert`.

## Versions
|Date|Version|Comment|
|----|-------|-------|
|2026-Dec-08|1.2.0|Bug fixes. `Get-OZODirectorySummary`: `Validates` is now _False_ for a path that doesn't exist or can't be read; an empty folder validates (with no error event); `totalSizeBytes` no longer counts each subfolder as 1 byte; SIDs of explicit (not inherited) access rules on child items are now collected in `objectSIDs`; names containing `[` or `]` no longer become problem paths; `newestChildWriteTime` is no longer the time of the check; a folder whose access rules name an identity that can't be translated back to a SID, such as _ALL APPLICATION PACKAGES_ (folders under _Program Files_ or _Windows_), now returns a summary instead of an error and no object, and a child item with such a rule is no longer a problem path (SIDs are now read directly from the access rules). `Test-OZOPath` writes its probe file only with `-Writable`, and now creates it in the folder it resolved with a single call that the system deletes on close, so no probe file is ever left behind (for example in a folder where files can be created but not deleted, which is now reported writable, or a folder with `[` or `]` in its name) and an existing file is never touched; results for ordinary folders are unchanged. `Get-OZOFileToBase64` reads PowerShell-drive paths and read-only files, and returns _File not found_ for a folder or an unreadable file instead of an error. `Set-OZOBase64ToFile` checks the folder it will write to literally (a folder named with `[` or `]`), returns _False_ and writes nothing for a path outside the file system (such as `HKCU:\` or `Variable:\`) or a `\\?\` or `\\.\` device path, resolves a bare file name or relative path against the PowerShell location (not the process's working directory), accepts PowerShell-drive paths, returns _False_ when the folder doesn't exist or isn't writable, returns _False_ (not _True_) when the write fails although something already exists at the path (a locked file, a folder, or an invalid Base-64 string outside a `try`), and honours `-WhatIf` and `-Confirm` before it checks or writes anything. `Test-OZOPath`, `Get-OZOFileToBase64`, `Set-OZOBase64ToFile` and `Get-OZOFileIsLocked` now return one result for every piped item (and `Get-OZOFileIsLocked` for every element of a `-Path` array), not only the last. The manifest now declares OZOLogger 1.1.0 or later, whose `Write-OZOProvider` the module uses (OZO is still required), declares the Desktop and Core editions, exports no variables, and is saved as UTF-8. Added strict mode, Pester tests and a `SECURITY.md`. Clarified licence notices: GPL-2.0-only (unchanged in substance from earlier versions, which named GPL version 2), and added a copyright line and a copy of the licence in the module folder.|
|2025-Jun-01|1.1.0|Added `Get-OZOFileIsLocked`; minor bugs and documentation updates.|
|2025-May-19|1.0.0|Initial release including `Get-OZODirectorySummary`.|
