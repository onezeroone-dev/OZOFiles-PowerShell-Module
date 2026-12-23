# OZOFiles

OZOFiles is a PowerShell module of file and folder functions: it checks whether a folder is readable or writable, finds the newest or oldest write time in a folder, detects locked files, converts files to and from Base64 text, and summarises a folder tree's size, long paths, problem paths and permissions. It also helps secure folders on Windows: it creates folders that only administrators can use, finds which accounts can change a file or folder, finds junctions and links, and checks whether a file was downloaded. It's aimed at administrators and script authors who work with files on Windows.

- [Prerequisites](#prerequisites)
- [Installation](#installation)
- [Getting started](#getting-started)
- [Functions](#functions)
- [Classes](#classes)
- [Known issues](#known-issues)
- [Logging](#logging)
- [Running the tests](#running-the-tests)
- [Changelog](#changelog)
- [License](#license)
- [Trademarks](#trademarks)
- [Security](#security)
- [Acknowledgements](#acknowledgements)

## Prerequisites

- Windows, with Windows PowerShell 5.1 or PowerShell 7. The unit tests are run in both.
- The [OZOLogger](https://www.powershellgallery.com/packages/OZOLogger) module, version 1.1.0 or later. `Install-Module` installs it with OZOFiles. If you copy the module by hand instead, install it first: `Import-Module OZOFiles` fails without it.
- Version 1.4.0 and later don't need the [OZO](https://www.powershellgallery.com/packages/OZO) module, which earlier versions listed as required but never used. If your own script uses OZO's functions, require OZO in your script, because installing or importing OZOFiles no longer brings it in.

## Installation

The module is published to the [PowerShell Gallery](https://learn.microsoft.com/powershell/gallery/overview). In an elevated (Administrator) PowerShell session, run:

```powershell
Install-Module -Name OZOFiles
Import-Module -Name OZOFiles
```

Upgrading from version 1.1.0 or earlier, which was signed with an older code-signing certificate, needs an extra step: follow [Verified upgrade across the code-signing certificate change](Documentation/Verified-Upgrade.md). The [upgrading notes in the change log](CHANGELOG.md#upgrading-from-version-110-or-earlier) explain why.

## Getting started

Create a folder with a file in it, check that the folder is writable, and convert the file to Base64:

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Force
Set-Content -Path (Join-Path -Path $Folder.FullName -ChildPath "example.txt") -Value "OZO"
Test-OZOPath -Path $Folder.FullName -Writable
Get-OZOFileToBase64 -Path (Join-Path -Path $Folder.FullName -ChildPath "example.txt")
```

```Output
True
T1pPDQo=
```

Summarise the folder, and check that the summary is valid before using it:

```powershell
$Summary = Get-OZODirectorySummary -Path $Folder.FullName
If ($Summary.Validates -eq $true) { $Summary.totalSizeBytes }
```

```Output
5
```

To remove the example folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse`.

## Functions

| Function | Description |
|----------|-------------|
| [Get-OZOAclWriter](Documentation/Get-OZOAclWriter.md) | Gets the accounts, other than Administrators and SYSTEM, that the permissions of a file or folder allow to change it. |
| [Get-OZOChildWriteTime](Documentation/Get-OZOChildWriteTime.md) | Gets the newest or oldest write time of the items in a folder. |
| [Get-OZODirectorySummary](Documentation/Get-OZODirectorySummary.md) | Gets a summary of a folder and everything under it. |
| [Get-OZOFileIsLocked](Documentation/Get-OZOFileIsLocked.md) | Determines whether a file is locked, so that it can't be opened for writing. |
| [Get-OZOFileToBase64](Documentation/Get-OZOFileToBase64.md) | Converts the contents of a file to a Base64 string. |
| [Get-OZOReparsePoint](Documentation/Get-OZOReparsePoint.md) | Gets the junctions, symbolic links and other reparse points at a path, and optionally above and under it. |
| [New-OZOAdminOnlyDirectorySecurity](Documentation/New-OZOAdminOnlyDirectorySecurity.md) | Creates an access control list for a folder that only Administrators and SYSTEM can use. |
| [New-OZODirectoryWithSecurity](Documentation/New-OZODirectoryWithSecurity.md) | Creates a new folder with an access control list applied as it is created. |
| [Set-OZOBase64ToFile](Documentation/Set-OZOBase64ToFile.md) | Decodes a Base64 string and writes the bytes to a file. |
| [Test-OZOAdminOnlyAcl](Documentation/Test-OZOAdminOnlyAcl.md) | Determines whether an access control list lets only Administrators and SYSTEM in. |
| [Test-OZOPath](Documentation/Test-OZOPath.md) | Determines whether a path exists and is readable, or is writable. |
| [Test-OZOZoneIdentifier](Documentation/Test-OZOZoneIdentifier.md) | Determines whether a file is marked as downloaded from the internet or another computer. |

`Get-OZOAclWriter`, `Get-OZOFileIsLocked`, `Get-OZOFileToBase64`, `Get-OZOReparsePoint`, `Set-OZOBase64ToFile`, `Test-OZOAdminOnlyAcl`, `Test-OZOPath` and `Test-OZOZoneIdentifier` accept pipeline input, and return results for each item.

The six functions added in version 1.3.0 (`Get-OZOAclWriter`, `Get-OZOReparsePoint`, `New-OZOAdminOnlyDirectorySecurity`, `New-OZODirectoryWithSecurity`, `Test-OZOAdminOnlyAcl` and `Test-OZOZoneIdentifier`) run only on Windows, and raise a `PlatformNotSupportedException` on other operating systems. Their path parameter is `LiteralPath`, so `[` and `]` are taken literally.

The older functions that take a path (`Get-OZOChildWriteTime`, `Get-OZODirectorySummary`, `Get-OZOFileIsLocked`, `Get-OZOFileToBase64`, `Set-OZOBase64ToFile` and `Test-OZOPath`) have a `Path` parameter that reads `[` and `]` as wildcard characters, as in earlier versions, and, since version 1.4.0, a `LiteralPath` parameter that takes them literally. Objects piped to these functions still bind to `Path`. `Get-OZODirectorySummary` and `Get-OZOChildWriteTime` skip hidden items unless you use their `-Force` parameter, added in version 1.4.0. (`Set-OZOBase64ToFile` has always read `Path` literally.)

## Classes

| Class | Description |
|-------|-------------|
| [OZODirectorySummary](Documentation/OZODirectorySummary.md) | Represents a summary of a folder and everything under it: size, newest write time, long paths, problem paths and security identifiers. |

## Known issues

Some results are surprising, but are kept unchanged because existing scripts may rely on them. Each function's page gives the details. In short:

- [Test-OZOPath](Documentation/Test-OZOPath.md#known-issues): with `-Path`, a folder whose name contains `[` and `]` and isn't escaped, such as `Lab [1]`, isn't readable, but `-Writable` can still return True. Use `-LiteralPath` for such names.
- [Get-OZOChildWriteTime](Documentation/Get-OZOChildWriteTime.md#known-issues) returns 1970-01-01 00:00:00 for an empty folder, as it does for a folder that doesn't exist.
- [Set-OZOBase64ToFile](Documentation/Set-OZOBase64ToFile.md#description) raises an error for an invalid Base64 string; inside a `try` block, or with `-ErrorAction Stop`, the error stops it rather than returning False.
- [Get-OZOFileIsLocked](Documentation/Get-OZOFileIsLocked.md#description) returns True for any file that can't be opened for writing, including a read-only file and a file you can't write, not only a file that another process holds open.

Version 1.4.0 fixed the results of `Test-OZOPath` on files, on empty folders and with `-WhatIf`, and made `Set-OZOBase64ToFile` refuse alternate data streams; see the [change log](CHANGELOG.md).

## Logging

The module writes one kind of message: when `Get-OZODirectorySummary` can't read the folder it was given, it writes an Error event that contains the folder's path to the Windows event log, through [OZOLogger](https://github.com/onezeroone-dev/OZOLogger-PowerShell-Module/blob/main/README.md). The event goes to the One Zero One provider when it is available, and otherwise to the Microsoft-Windows-PowerShell provider with event ID 4100. Nothing is written to the console.

Paths often contain user names, such as `C:\Users\<name>\...`, so these events can contain personal data. Before you deploy, see OZOLogger's guidance on [what not to log](https://github.com/onezeroone-dev/OZOLogger-PowerShell-Module/blob/main/README.md#what-not-to-log). An [OZODirectorySummary](Documentation/OZODirectorySummary.md) can also identify people: its `objectSIDs` property holds security identifiers (SIDs) of people and groups in your directory, and its path properties can contain user names. Treat a summary you save or share like any other report about people: keep it only as long as you need it, and share it only with those who need it.

## Running the tests

The unit tests are in the `Tests` folder and use [Pester](https://pester.dev) 5.5 or later. They create files only in Pester's temporary `TestDrive:` folder, refuse any file write by the module outside it, through the cmdlets and wrappers they guard, and replace the event log with a test double, so they never need Administrator rights. From the repository root, in a session that isn't elevated, run them in both PowerShell 7 and Windows PowerShell 5.1:

```powershell
pwsh -NoProfile -File .\Tests\Invoke-UnitTests.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tests\Invoke-UnitTests.ps1
```

The script exits with 0 only when every test passes, and refuses to run in an elevated session. To install Pester, run `Install-Module -Name Pester -Scope CurrentUser -Force -SkipPublisherCheck`; `-Force` is needed beside the Pester 3.4.0 that comes with Windows.

To check the code with [PSScriptAnalyzer](https://learn.microsoft.com/powershell/utility-modules/psscriptanalyzer/overview), run:

```powershell
Invoke-ScriptAnalyzer -Path . -Recurse -Settings .\PSScriptAnalyzerSettings.psd1
```

## Changelog

See [CHANGELOG.md](CHANGELOG.md).

## License

Copyright (C) 2025-2026 Andy Lievertz.

This module is free software, released under the [GNU General Public License, version 3 only (GPL-3.0-only)](LICENSE). It comes with no warranty, to the extent permitted by law; see sections 15 and 16 of the licence. Version 1.4.0 is the first release under version 3; versions 1.3.0 and earlier were released under version 2 of the licence, and keep the licence they shipped with.

## Trademarks

Microsoft, PowerShell and Windows are trademarks of the Microsoft group of companies. Anthropic, Claude and Claude Code are trademarks of Anthropic PBC. This project isn't affiliated with, sponsored by or endorsed by either organisation; their names are used only to identify the software that the module works with or was built with.

## Security

To report a security problem, see [SECURITY.md](SECURITY.md).

`Set-OZOBase64ToFile` and `Test-OZOPath -Writable` create files. Don't run them in an elevated session against a folder that other users can write to: a link or junction that someone places there can redirect the write to another location.

`New-OZODirectoryWithSecurity` refuses to create a folder under a junction or link, and checks again after creating it, but it can't make an existing parent folder safe. In an elevated session, create folders only under parents that no account other than Administrators and SYSTEM owns or can change (check with `Get-OZOAclWriter`).

## Acknowledgements

Special thanks to my employer, [Sonic Healthcare USA](https://sonichealthcareusa.com), who supports the growth of my PowerShell skillset and enables me to contribute portions of my work product to the PowerShell community.

The maintainer wrote versions 1.0.0 and 1.1.0 of this module. Version 1.2.0 and later were developed with Claude (Anthropic) through Claude Code. The maintainer directed that work and remains responsible for the whole module.
