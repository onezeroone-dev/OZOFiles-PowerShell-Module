# OZOFiles PowerShell Module

## Installation
This module is published to [PowerShell Gallery](https://learn.microsoft.com/en-us/powershell/scripting/gallery/overview?view=powershell-5.1). Ensure your system is configured for this repository then execute the following in an _Administrator_ PowerShell:

```powershell
Install-Module OZOFiles
```

Upgrading from version 1.1.0 or earlier, which was signed with an older code-signing certificate, needs an extra step; see [upgrading from version 1.1.0 or earlier in the change log](CHANGELOG.md#upgrading-from-version-110-or-earlier).

## Usage
Import this module in your script or console to make the functions available for use:

```powershell
Import-Module OZOFiles
```

## Functions

- [Get-OZOChildWriteTime](Documentation/Get-OZOChildWriteTime.md)
- [Get-OZODirectorySummary](Documentation/Get-OZODirectorySummary.md)
- [Get-OZOFileIsLocked](Documentation/Get-OZOFileIsLocked.md)
- [Get-OZOFileToBase64](Documentation/Get-OZOFileToBase64.md)
- [Set-OZOBase64ToFile](Documentation/Set-OZOBase64tofile.md)
- [Test-OZOPath](Documentation/Test-OZOPath.md)

## Classes

- [OZODirectorySummary](Documentation/OZODirectorySummary.md)

## License
This module is licensed under the [GNU General Public License (GPL) version 2.0](LICENSE).

## Acknowledgements
Special thanks to my employer, [Sonic Healthcare USA](https://sonichealthcareusa.com), who supports the growth of my PowerShell skillset and enables me to contribute portions of my work product to the PowerShell community.
