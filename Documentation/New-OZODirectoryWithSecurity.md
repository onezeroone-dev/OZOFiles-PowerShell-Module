# New-OZODirectoryWithSecurity

Module: [OZOFiles](../README.md)

Creates a new folder with an access control list applied as it is created.

## Syntax

### Default (Default)

```Syntax
New-OZODirectoryWithSecurity
    [-LiteralPath] <String>
    [-Security] <DirectorySecurity>
    [-CreateParents]
    [-WhatIf]
    [-Confirm]
    [<CommonParameters>]
```

## Description

The `New-OZODirectoryWithSecurity` function creates a folder that must not exist yet, with an access control list (ACL) that Windows applies as the folder is created, so that the folder is never open to other accounts, even for a moment.

The parent folder must exist. If it doesn't, the function raises a `System.IO.DirectoryNotFoundException` and changes nothing, unless you use `CreateParents`, which creates the missing parent folders one level at a time, each with the same access control list and the same checks as the folder itself.

If anything already exists at the path (a file, a folder, or a link, even one whose target is gone), the function raises a `System.IO.IOException` and changes nothing. It refuses because Windows would return an existing folder without applying the new list.

If the nearest existing parent folder, or any folder above it, is a junction, symbolic link or other reparse point, the function raises a `System.UnauthorizedAccessException` and changes nothing.

The function then reads the owner of the nearest existing parent folder. If that owner isn't Administrators, SYSTEM, TrustedInstaller (which owns `C:\`, `C:\Windows` and `C:\Program Files`) or the account running the function, it writes a warning that names the folder, its owner and what to do, and still creates the folder. It also warns, and still creates the folder, if the owner can't be read. An owner can always change a folder's permissions, so another account that owns the parent could later move the new folder away and put its own in its place.

After creating the folder, the function reads its access control list back and checks that:

- it has exactly the explicit entries of `Security`;
- it is protected from inheritance, when `Security` is;
- it has the owner that `Security` names, or, if `Security` names none, it is owned by Administrators, SYSTEM or the account running the function.

If any of these doesn't match, another account created or changed the folder between the check and the creation, and the function raises a `System.UnauthorizedAccessException`. Finally, the function checks the new folder and all its parents for reparse points again, and raises a `System.UnauthorizedAccessException` if one appeared while the folder was being created.

The function returns the new folder. Relative paths are resolved against the current PowerShell location. A path outside the file system, such as `HKCU:\`, or a `\\?\` or `\\.\` device path raises a `System.ArgumentException`. Every error stops the function and carries the original .NET exception, so a typed `Catch` block matches it.

The function runs only on Windows; on other operating systems it raises a `PlatformNotSupportedException`.

## Examples

### Example 1: Create a folder that only administrators can use

```powershell
New-OZODirectoryWithSecurity -LiteralPath "C:\Builds\Staging" -Security (New-OZOAdminOnlyDirectorySecurity)
```

```Output
    Directory: C:\Builds

Mode                 LastWriteTime         Length Name
----                 -------------         ------ ----
d----          2026-12-15    23:04                Staging
```

This command, run elevated, creates the Staging folder so that only Administrators and SYSTEM can use it, and returns the folder.

### Example 2: Create a private folder without elevation

```powershell
$Security = [System.Security.AccessControl.DirectorySecurity]::new()
$Security.SetAccessRuleProtection($true, $false)
ForEach ($Sid in [System.Security.Principal.WindowsIdentity]::GetCurrent().User, [System.Security.Principal.SecurityIdentifier]::new("S-1-5-18")) {
    $Security.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new($Sid, "FullControl", "ContainerInherit, ObjectInherit", "None", "Allow"))
}
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Force
$null = New-OZODirectoryWithSecurity -LiteralPath (Join-Path -Path $Folder.FullName -ChildPath "Private") -Security $Security
```

These commands build an access control list that gives only the current user and SYSTEM full control, and blocks inheritance. They name no owner, so they don't need an elevated session. They then create the Private folder with it, discarding the returned folder. To remove the example folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse`.

### Example 3: See what would be created

```powershell
New-OZODirectoryWithSecurity -LiteralPath "C:\Builds\Staging" -Security (New-OZOAdminOnlyDirectorySecurity) -WhatIf
```

```Output
What if: Performing the operation "Create the folder with the given access control list" on target "C:\Builds\Staging".
```

This command shows the folder it would create, creates nothing and returns no output.

### Example 4: Handle a folder that already exists

```powershell
Try {
    $null = New-OZODirectoryWithSecurity -LiteralPath "C:\Builds\Staging" -Security (New-OZOAdminOnlyDirectorySecurity)
} Catch [System.IO.IOException] {
    Write-Warning -Message $_.Exception.Message
}
```

```Output
WARNING: 'C:\Builds\Staging' already exists.
```

These commands, run elevated a second time, catch the error raised because the folder already exists.

### Example 5: Create missing parent folders too

```powershell
$null = New-OZODirectoryWithSecurity -LiteralPath "C:\Builds\Staging\Logs" -Security (New-OZOAdminOnlyDirectorySecurity) -CreateParents
```

This command, run elevated, creates Staging if it is missing and then Logs inside it, each so that only Administrators and SYSTEM can use it. Without `CreateParents`, it would raise a `System.IO.DirectoryNotFoundException` if Staging were missing.

### Example 6: Create a folder under a parent that another account owns

```powershell
$null = New-OZODirectoryWithSecurity -LiteralPath "C:\Shared\Staging" -Security (New-OZOAdminOnlyDirectorySecurity)
```

```Output
WARNING: 'C:\Shared' is owned by CONTOSO\jdoe (S-1-5-21-1004336348-1177238915-682003330-1104), not by Administrators, SYSTEM, TrustedInstaller or the account running this command, so that account could later move 'C:\Shared\Staging' away and put its own folder in its place. Create the folder under a parent that only administrators control, or make Administrators the owner of 'C:\Shared'.
```

This command, run elevated, creates Staging under `C:\Shared`, which another account owns, and warns about it. To stop before anything is created instead, add `-WarningAction Stop`.

## Parameters

### -Confirm

Prompts you for confirmation before creating the folder.

#### Parameter properties

| | |
|---|---|
| Type: | SwitchParameter |
| Default value: | False |
| Supports wildcards: | False |
| DontShow: | False |
| Aliases: | cf |

#### Parameter sets

(All)

| | |
|---|---|
| Position: | Named |
| Mandatory: | False |
| Value from pipeline: | False |
| Value from pipeline by property name: | False |
| Value from remaining arguments: | False |

### -CreateParents

Also creates any missing parent folders, one level at a time, each with `Security` and the same checks as the folder itself.

#### Parameter properties

| | |
|---|---|
| Type: | SwitchParameter |
| Default value: | False |
| Supports wildcards: | False |
| DontShow: | False |

#### Parameter sets

(All)

| | |
|---|---|
| Position: | Named |
| Mandatory: | False |
| Value from pipeline: | False |
| Value from pipeline by property name: | False |
| Value from remaining arguments: | False |

### -LiteralPath

Specifies the path of the folder to create. A relative path is resolved against the current PowerShell location, and characters such as `[` and `]` are taken literally.

#### Parameter properties

| | |
|---|---|
| Type: | String |
| Default value: | None |
| Supports wildcards: | False |
| DontShow: | False |

#### Parameter sets

(All)

| | |
|---|---|
| Position: | 0 |
| Mandatory: | True |
| Value from pipeline: | False |
| Value from pipeline by property name: | False |
| Value from remaining arguments: | False |

### -Security

Specifies the access control list for the folder, such as the output of [New-OZOAdminOnlyDirectorySecurity](New-OZOAdminOnlyDirectorySecurity.md).

#### Parameter properties

| | |
|---|---|
| Type: | DirectorySecurity |
| Default value: | None |
| Supports wildcards: | False |
| DontShow: | False |

#### Parameter sets

(All)

| | |
|---|---|
| Position: | 1 |
| Mandatory: | True |
| Value from pipeline: | False |
| Value from pipeline by property name: | False |
| Value from remaining arguments: | False |

### -WhatIf

Shows what would happen if the function runs. The function creates nothing and returns no output.

#### Parameter properties

| | |
|---|---|
| Type: | SwitchParameter |
| Default value: | False |
| Supports wildcards: | False |
| DontShow: | False |
| Aliases: | wi |

#### Parameter sets

(All)

| | |
|---|---|
| Position: | Named |
| Mandatory: | False |
| Value from pipeline: | False |
| Value from pipeline by property name: | False |
| Value from remaining arguments: | False |

### CommonParameters

This function supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_commonparameters).

## Inputs

### None

You can't pipe objects to this function.

## Outputs

### System.IO.DirectoryInfo

This function returns the new folder. It returns no output with `WhatIf`, or when you decline `Confirm`. In a script, use `$null = New-OZODirectoryWithSecurity ...` if you don't need the folder.

## Notes

- The checks can't make an existing parent folder safe. If an account other than Administrators and SYSTEM owns the parent or can delete what is in it (see [Get-OZOAclWriter](Get-OZOAclWriter.md)), that account can later move the new folder away and put its own in its place. Create folders only under parents that other accounts can't change.
- The owner warning covers only the nearest existing parent folder's owner: not that folder's permissions, and not the owners of the folders above it. The account running the function is accepted as the owner, because a folder it owns is already under its control. When the function runs elevated, programs that the same account runs without elevation can still change such a folder.
- With `-WarningAction Stop`, the owner warning stops the function before anything is created. Pass it on the call itself: `$WarningPreference` set in a script doesn't reach a module's functions. With `WhatIf`, the owner isn't read and no warning is written.
- When `Security` names Administrators as the owner, as the list from `New-OZOAdminOnlyDirectorySecurity` does, the session must be elevated. Otherwise the folder isn't created and the function raises the error.
- When `Security` names no owner, the check after creation accepts Administrators, SYSTEM or the account running the function as the owner, so it can't tell a folder that the same account made first with exactly the same protected entries. Name an owner when that matters.
- If the check after creation fails, the folder is left in place for you to inspect.

## Related Links

- [New-OZOAdminOnlyDirectorySecurity](New-OZOAdminOnlyDirectorySecurity.md)
- [Test-OZOAdminOnlyAcl](Test-OZOAdminOnlyAcl.md)
- [Get-OZOReparsePoint](Get-OZOReparsePoint.md)
- [OZOFiles module](../README.md)
