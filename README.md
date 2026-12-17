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
- The [OZOLogger](https://www.powershellgallery.com/packages/OZOLogger) module, version 1.1.0 or later, and the [OZO](https://www.powershellgallery.com/packages/OZO) module, version 1.6.0 or later. `Install-Module` installs them with OZOFiles. If you copy the module by hand instead, install them first: `Import-Module OZOFiles` fails without them.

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

## Classes

| Class | Description |
|-------|-------------|
| [OZODirectorySummary](Documentation/OZODirectorySummary.md) | Represents a summary of a folder and everything under it: size, newest write time, long paths, problem paths and security identifiers. |

## Known issues

Some results are wrong or surprising, but are kept unchanged for now because existing scripts may rely on them. Each function's page lists the details under *Known issues*. In short:

- [Test-OZOPath](Documentation/Test-OZOPath.md#known-issues) is meant for folders. On a file, its readable and writable results are wrong, and an empty folder isn't readable. With `-WhatIf`, `-Writable` returns False.
- [Get-OZOFileIsLocked](Documentation/Get-OZOFileIsLocked.md#known-issues) returns True for a read-only file, and for a file you can't write.
- [Get-OZODirectorySummary](Documentation/Get-OZODirectorySummary.md#known-issues) and [Get-OZOChildWriteTime](Documentation/Get-OZOChildWriteTime.md#known-issues) skip hidden items. System items that aren't also hidden are counted.
- [Set-OZOBase64ToFile](Documentation/Set-OZOBase64ToFile.md#known-issues) raises an error for an invalid Base64 string; inside a `try` block, or with `-ErrorAction Stop`, the error stops it rather than returning False. For an alternate data stream (`file.txt:stream`), PowerShell 7 writes the stream and returns True, while Windows PowerShell 5.1 writes an error and returns False.
- The `Path` parameters of the functions from before version 1.3.0 treat `[` and `]` as wildcard characters, so a path whose name contains them may not be found. The `LiteralPath` parameters of the newer functions take them literally.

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

This module is free software, released under the [GNU General Public License, version 2 only (GPL-2.0-only)](LICENSE). It comes with no warranty, to the extent permitted by law; see sections 11 and 12 of the licence.

## Trademarks

Microsoft, Windows and PowerShell are trademarks of the Microsoft group of companies. Claude and Claude Code are trademarks of Anthropic. This project isn't affiliated with, sponsored by or endorsed by either organisation; their names are used only to identify the software that the module works with or was built with.

## Security

To report a security problem, see [SECURITY.md](SECURITY.md).

`Set-OZOBase64ToFile` and `Test-OZOPath -Writable` create files. Don't run them in an elevated session against a folder that other users can write to: a link or junction that someone places there can redirect the write to another location.

`New-OZODirectoryWithSecurity` refuses to create a folder under a junction or link, and checks again after creating it, but it can't make an existing parent folder safe. In an elevated session, create folders only under parents that no account other than Administrators and SYSTEM owns or can change (check with `Get-OZOAclWriter`).

## Acknowledgements

Special thanks to my employer, [Sonic Healthcare USA](https://sonichealthcareusa.com), who supports the growth of my PowerShell skillset and enables me to contribute portions of my work product to the PowerShell community.

The maintainer wrote versions 1.0.0 and 1.1.0.

Versions 1.2.0 and 1.3.0 of this module, including their code changes, tests and documentation, were developed with Claude (Anthropic) through Claude Code, working as a consultant alongside the agents Pshelly (PowerShell code and tests), Contesta (test audits), PaulBlart (security reviews), Lawra (licensing and privacy review) and Commela (comments and documentation). The consultant and the agents are all Claude, run with different instructions. The maintainer directed and reviewed all of this work and remains responsible for it.
