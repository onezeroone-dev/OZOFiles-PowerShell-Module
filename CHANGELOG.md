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
|2025-Jun-01|1.1.0|Added `Get-OZOFileIsLocked`; minor bugs and documentation updates.|
|2025-May-19|1.0.0|Initial release including `Get-OZODirectorySummary`.|
