# Verified upgrade across the code-signing certificate change

One Zero One's PowerShell modules (OZO, OZOAD, OZOFiles, OZOLogger,
OZORegistry, OZOStrings and OZOTaskScheduler) are signed with Andy
Lievertz's (One Zero One) code-signing certificates. Newer versions are signed with a new certificate
(Sectigo) than older ones (SSL.com); OZOTaskScheduler has only ever been
signed with the Sectigo certificate. Because the signer changed,
`Install-Module` and `Update-Module` won't install a newer version over an
older one: the error says the Authenticode issuer of the new version
doesn't match the installed one (for OZOLogger 1.2.0, that it "is not
catalog signed").

Don't work around this with `-SkipPublisherCheck`. The procedure below
downloads the module and its dependencies once, checks the signature of
every code file against the certificates' thumbprints, and installs exactly
the files it checked.

## What the check trusts

The check compares each signer's **thumbprint**, not its name: a name can
be bought by anyone, but a thumbprint identifies one certificate.

| Certificate | Thumbprint (SHA1) | Valid to |
|---|---|---|
| Sectigo, `CN=Lievertz Andrew Hubert` (current) | `19427FB7C35C0984D42122170FA173B9242D529D` | 2027-09-14 |
| SSL.com, `CN=Andrew Lievertz` (older versions) | `A3578C21BB902AFE618CF8E8E052607060227971` | 2025-11-16 (expired) |

Signatures made with the SSL.com certificate stay valid after it expired
because they carry a timestamp from before expiry; the check requires a
timestamp on every signature.

OZOLogger 1.2.0 and OZO 1.9.0 were published with unsigned manifests
(`OZOLogger.psd1` and `OZO.psd1`); their other code is signed. The check
accepts each of those files only if its SHA256 hash matches the released
file: `1DCD2DDB000F36DEFF8D15E0C1B7D6D9AD75F9B5D49F63D63786C47ACC36003C`
for OZOLogger 1.2.0 and
`6E8CCD7234BA083A903D6A0B57EBD7F872FBB5BE48F72EA0A78B16157481663E` for
OZO 1.9.0. OZOTaskScheduler 1.1.0 was published the same way, with an
unsigned `OZOTaskScheduler.psd1`, which the check accepts only if its
SHA256 hash is
`B31FE0E0F905AC4AB5979CC24A60FCFDE99AE65D221D6D5A80833318CD771CE2`. Later
versions (OZOLogger 1.2.1, OZO 1.9.1 and OZOTaskScheduler 1.1.1) are fully
signed.

`LICENSE` and `PSGetModuleInfo.xml` are accepted without a check when they
sit beside a module's manifest, because they're data, not code. Any other
unsigned file, and any link or junction, fails the check.

Copy the thumbprints from this page on GitHub, not from a downloaded
package: they're what everything else is checked against.

## The procedure

Run every step in one PowerShell session. For an all-users install, start
that session elevated (Run as administrator) before step 1. Windows
PowerShell 5.1 and PowerShell 7 both work, and steps 1 to 4 change nothing
on the machine, except that `Save-Module` may ask once to install the NuGet
provider.

### 1. Load the check

Paste this whole block. It defines the check, the list of module folders to
check, and what the check trusts.

The code on this page may be copied, changed and reused without restriction.

```powershell
Function Test-OZOModuleFile {
    <#
        .SYNOPSIS
        Checks every file in one or more saved or installed module folders before the modules are used.
        .DESCRIPTION
        Walks each folder recursively, hidden files included. A code file (.ps1, .psm1, .psd1, .ps1xml, .cdxml, .cat, .dll, .exe) passes only when its Authenticode signature is Valid, carries a timestamp and was made by a certificate whose thumbprint is in AllowedThumbprint, or when its name and SHA256 hash match a PinnedFile entry. LICENSE and PSGetModuleInfo.xml pass without a check only when they sit beside the module's manifest. Anything else, and any link or junction, fails. Returns one object per file; nothing is thrown for a failed file.
        .PARAMETER Path
        The folders to check, such as the Save-Module folder or an installed module's folder.
        .PARAMETER AllowedThumbprint
        The SHA1 thumbprints of the signing certificates to accept.
        .PARAMETER PinnedFile
        Known unsigned files to accept, as hashtables with Name and Sha256 keys.
        .EXAMPLE
        Test-OZOModuleFile -Path $Save -AllowedThumbprint $OZOThumbprints -PinnedFile $OZOPinnedFiles
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    Param (
        [Parameter(Mandatory = $true)][ValidateNotNullOrEmpty()][String[]] $Path,
        [Parameter(Mandatory = $true)][ValidateNotNullOrEmpty()][String[]] $AllowedThumbprint,
        [Parameter(Mandatory = $false)][Hashtable[]] $PinnedFile = @()
    )
    $CodeExtensions = @('.ps1', '.psm1', '.psd1', '.ps1xml', '.cdxml', '.cat', '.dll', '.exe')
    $DataFileNames  = @('LICENSE', 'PSGetModuleInfo.xml')
    ForEach ($Folder in $Path) {
        $Items = @(Get-ChildItem -LiteralPath $Folder -Recurse -Force -ErrorAction Stop)
        If (@($Items | Where-Object { -not $_.PSIsContainer }).Count -eq 0) {
            [PSCustomObject]@{ Result = 'Fail'; Path = $Folder; Detail = 'No files found' }
        }
        ForEach ($Item in $Items) {
            $Result = 'Fail'
            If ($Item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
                $Detail = 'Link or junction'
            } ElseIf ($Item.PSIsContainer) {
                Continue
            } ElseIf ($CodeExtensions -contains $Item.Extension.ToLowerInvariant()) {
                $Signature = Get-AuthenticodeSignature -LiteralPath $Item.FullName
                $Hash      = (Get-FileHash -LiteralPath $Item.FullName -Algorithm SHA256).Hash
                $Pinned    = @($PinnedFile | Where-Object { $_.Name -eq $Item.Name -and $_.Sha256 -eq $Hash })
                $Signer    = $Signature.SignerCertificate
                If ($Signature.Status -eq 'Valid' -and $Signature.SignatureType -eq 'Authenticode' -and $null -ne $Signer -and $AllowedThumbprint -contains $Signer.Thumbprint -and $null -ne $Signature.TimeStamperCertificate) {
                    $Result = 'Pass'
                    $Detail = 'Signed by ' + $Signer.Thumbprint
                } ElseIf ($Pinned.Count -gt 0) {
                    $Result = 'Pass'
                    $Detail = 'Unsigned; SHA256 matches the pinned hash'
                } Else {
                    $Thumbprint = 'none'
                    If ($null -ne $Signer) { $Thumbprint = $Signer.Thumbprint }
                    $Detail = 'Status ' + $Signature.Status + '; signer ' + $Thumbprint + '; timestamped ' + ($null -ne $Signature.TimeStamperCertificate)
                }
            } ElseIf ($DataFileNames -contains $Item.Name) {
                # A data file passes only beside the module's manifest: <Name>\<Version>\<file> or <Name>\<file>
                $Directory = $Item.Directory
                $ManifestNames = @(($Directory.Name + '.psd1'))
                If ($null -ne $Directory.Parent) { $ManifestNames += ($Directory.Parent.Name + '.psd1') }
                If (@($ManifestNames | Where-Object { Test-Path -LiteralPath (Join-Path -Path $Directory.FullName -ChildPath $_) -PathType Leaf }).Count -gt 0) {
                    $Result = 'Pass'
                    $Detail = 'Data file beside the manifest, not code'
                } Else {
                    $Detail = 'Data file name outside the module root'
                }
            } Else {
                $Detail = 'Unexpected file type'
            }
            [PSCustomObject]@{ Result = $Result; Path = $Item.FullName; Detail = $Detail }
        }
    }
}
Function Get-OZOModuleRoot {
    <#
        .SYNOPSIS
        Lists every folder that either PowerShell edition searches for modules, plus both editions' standard folders.
        .DESCRIPTION
        Combines this session's PSModulePath with the current user's and all users' module folders for Windows PowerShell 5.1 and PowerShell 7, so a check run in one edition also covers the other. Returns only folders that exist.
        .EXAMPLE
        Get-OZOModuleRoot
    #>
    [CmdletBinding()]
    [OutputType([String])]
    Param ()
    $Documents = [Environment]::GetFolderPath('MyDocuments')
    $Candidates = @($env:PSModulePath -split [System.IO.Path]::PathSeparator) + @(
        (Join-Path -Path $Documents -ChildPath 'PowerShell\Modules'),
        (Join-Path -Path $Documents -ChildPath 'WindowsPowerShell\Modules'),
        (Join-Path -Path $env:ProgramFiles -ChildPath 'PowerShell\Modules'),
        (Join-Path -Path $env:ProgramFiles -ChildPath 'WindowsPowerShell\Modules')
    )
    $Candidates | Where-Object { -not [String]::IsNullOrWhiteSpace($_) } | ForEach-Object { $_.TrimEnd('\') } | Sort-Object -Unique | Where-Object { Test-Path -LiteralPath $_ -PathType Container }
}
# Thumbprints of Andy Lievertz's (One Zero One) code-signing certificates: Sectigo (current, expires 2027-09-14) and SSL.com (old, expired 2025-11-16)
$OZOThumbprints = @('19427FB7C35C0984D42122170FA173B9242D529D', 'A3578C21BB902AFE618CF8E8E052607060227971')
# OZOLogger 1.2.0, OZO 1.9.0 and OZOTaskScheduler 1.1.0 were published with unsigned manifests; these are their SHA256 hashes, checked against the v1.2.0, v1.9.0 and v1.1.0 release tags on GitHub
$OZOPinnedFiles = @(
    @{ Name = 'OZOLogger.psd1'; Sha256 = '1DCD2DDB000F36DEFF8D15E0C1B7D6D9AD75F9B5D49F63D63786C47ACC36003C' },
    @{ Name = 'OZO.psd1'; Sha256 = '6E8CCD7234BA083A903D6A0B57EBD7F872FBB5BE48F72EA0A78B16157481663E' },
    @{ Name = 'OZOTaskScheduler.psd1'; Sha256 = 'B31FE0E0F905AC4AB5979CC24A60FCFDE99AE65D221D6D5A80833318CD771CE2' }
)
$OZOModuleNames = @('OZO', 'OZOAD', 'OZOFiles', 'OZOLogger', 'OZORegistry', 'OZOStrings', 'OZOTaskScheduler')
```

### 2. Save the module and its dependencies to a new private folder

Set the module and version you want, then save them. The folder is new and
under your own `TEMP`, so other standard users can't change the files in
it. The copy is still checked again after installing, in case anything
changed them.

```powershell
$Name    = 'OZOLogger'
$Version = '1.2.1'
$Save = Join-Path -Path $env:TEMP -ChildPath ('OZO-Verify-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $Save -ErrorAction Stop | Out-Null
# PowerShellGet (Windows PowerShell 5.1 and PowerShell 7)
Save-Module -Name $Name -RequiredVersion $Version -Repository PSGallery -Path $Save -ErrorAction Stop
# Or, with PSResourceGet (built into PowerShell 7.4 and later), instead of the line above:
# Save-PSResource -Name $Name -Version $Version -Repository PSGallery -Path $Save -IncludeXml -TrustRepository -ErrorAction Stop
Get-ChildItem -LiteralPath $Save -Directory | Get-ChildItem -Directory | ForEach-Object { $_.Parent.Name + ' ' + $_.Name }
```

The last line lists what was saved: the module and every dependency. Check
it's what you expect.

### 3. Check every saved file

```powershell
$Results = @(Test-OZOModuleFile -Path $Save -AllowedThumbprint $OZOThumbprints -PinnedFile $OZOPinnedFiles)
$Results | Format-Table -Property Result, Detail, Path -AutoSize
If (@($Results | Where-Object { $_.Result -ne 'Pass' }).Count -gt 0) { Throw 'Verification failed: do not install. Delete the folder in $Save.' }
```

Every row must say `Pass`. If any fails, stop and see "If a check fails".

### 4. Check the OZO modules already installed

PowerShell loads a module, and a module's dependencies, from the first
folder in its search path that has them, and per-user folders come before
the all-users ones. So every OZO module already installed, in either
edition's folders, is checked before anything is installed or imported.

```powershell
$Existing = @(Get-OZOModuleRoot | ForEach-Object { $Root = $_; $OZOModuleNames | ForEach-Object { Join-Path -Path $Root -ChildPath $_ } } | Where-Object { Test-Path -LiteralPath $_ -PathType Container })
$Existing
$Installed = @()
If ($Existing.Count -gt 0) { $Installed = @(Test-OZOModuleFile -Path $Existing -AllowedThumbprint $OZOThumbprints -PinnedFile $OZOPinnedFiles) }
If (@($Installed | Where-Object { $_.Result -ne 'Pass' }).Count -gt 0) { $Installed | Where-Object { $_.Result -ne 'Pass' } | Format-Table -Property Result, Detail, Path -AutoSize; Throw 'An installed OZO module failed verification: do not import it. See "If a check fails".' }
```

It lists the module folders it checked and stops if any file fails. This
step is also the whole check for anyone who already installed a new version
with `Install-Module -SkipPublisherCheck`: run steps 1 and 4, before
importing the module in a new session.

### 5. Install the checked copy

Choose where to install. Don't run `Install-Module` or `Update-Module`
here: they download the module again, and that copy hasn't been checked.

```powershell
# All users, both editions (the session must be elevated):
$Destination = Join-Path -Path $env:ProgramFiles -ChildPath 'WindowsPowerShell\Modules'
# Or the current user only, PowerShell 7:
# $Destination = Join-Path -Path ([Environment]::GetFolderPath('MyDocuments')) -ChildPath 'PowerShell\Modules'
# Or the current user only, Windows PowerShell 5.1 (repeat this step with it if you use both editions):
# $Destination = Join-Path -Path ([Environment]::GetFolderPath('MyDocuments')) -ChildPath 'WindowsPowerShell\Modules'
ForEach ($VersionFolder in @(Get-ChildItem -LiteralPath $Save -Directory | Get-ChildItem -Directory)) {
    $ModuleFolder = Join-Path -Path $Destination -ChildPath $VersionFolder.Parent.Name
    $Target       = Join-Path -Path $ModuleFolder -ChildPath $VersionFolder.Name
    If (Test-Path -LiteralPath $Target) {
        # Already installed: keep it only if it passes the same check
        If (@(Test-OZOModuleFile -Path $Target -AllowedThumbprint $OZOThumbprints -PinnedFile $OZOPinnedFiles | Where-Object { $_.Result -ne 'Pass' }).Count -gt 0) { Throw ($Target + ' is already installed and failed verification: do not import it. See "If a check fails".') }
        Continue
    }
    # Copy to a staging folder that PowerShell won't load, check it there, and only then give it its version name
    $Staging = Join-Path -Path $ModuleFolder -ChildPath ('.' + $VersionFolder.Name + '.verify-' + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $ModuleFolder -Force -ErrorAction Stop | Out-Null
    Copy-Item -LiteralPath $VersionFolder.FullName -Destination $Staging -Recurse -Force -ErrorAction Stop
    $Check = @(Test-OZOModuleFile -Path $Staging -AllowedThumbprint $OZOThumbprints -PinnedFile $OZOPinnedFiles)
    If (@($Check | Where-Object { $_.Result -ne 'Pass' }).Count -gt 0) {
        Remove-Item -LiteralPath $Staging -Recurse -Force
        $Check | Where-Object { $_.Result -ne 'Pass' } | Format-Table -Property Result, Detail, Path -AutoSize
        Throw ('The copy of ' + $VersionFolder.Parent.Name + ' ' + $VersionFolder.Name + ' failed verification and was removed. Do not import it.')
    }
    Rename-Item -LiteralPath $Staging -NewName $VersionFolder.Name -ErrorAction Stop
}
```

Each module version goes into its own `<Name>\<Version>` folder beside any
older versions, which stay as they are. Each copy goes first into a hidden
staging folder that PowerShell won't load (`<Name>\.<Version>.verify-...`),
is checked there, and only then gets its version name; a copy that fails is
deleted. A version that's already installed is kept only if it passes the
same check, and is never overwritten.

### 6. Import it by path, then tidy up

```powershell
Import-Module -Name (Join-Path -Path $Destination -ChildPath ($Name + '\' + $Version + '\' + $Name + '.psd1')) -ErrorAction Stop
Remove-Item -LiteralPath $Save -Recurse -Force
```

Importing by the manifest's full path loads exactly the copy that was just
checked, even if another copy of the same version sits earlier in the
search path. Its dependencies load by name, from the copies step 4 checked.

When you're satisfied, remove the old version, for example
`Uninstall-Module -Name OZOLogger -RequiredVersion 1.1.0` (or delete its
version folder), so later updates aren't compared against the old
certificate.

### If a check fails

- **Step 3 (the saved copy):** don't install. Delete the folder in `$Save`
  and try again later; if it fails again, report it (see the repo's
  `SECURITY.md`).
- **Step 4 or 5 (an installed copy):** don't import it. Remove that version
  folder (or `Uninstall-Module -Name <Name> -RequiredVersion <Version>`),
  then start again from step 2. If you can't rule out that the failing copy
  was imported before (by you, a script or a scheduled task), treat the
  machine as possibly compromised and report it.

## What the check doesn't cover

- Modules that come with Windows, such as ActiveDirectory (RSAT, needed by
  OZOAD), aren't downloaded or checked here.
- Uninstalling the old version and then running `Install-Module` also
  works, but it checks no signer: it trusts the PowerShell Gallery as a
  first install does.
