# Get-OZOAclWriter

Module: [OZOFiles](../README.md)

Gets the accounts, other than Administrators and SYSTEM, that the permissions of a file or folder allow to change it.

## Syntax

### LiteralPath (Default)

```Syntax
Get-OZOAclWriter
    -LiteralPath <String>
    [-IdentityFilter <String[]>]
    [-ExcludeInheritOnly]
    [-Right <FileSystemRights>]
    [<CommonParameters>]
```

### AclObject

```Syntax
Get-OZOAclWriter
    -AclObject <FileSystemSecurity>
    [-IdentityFilter <String[]>]
    [-ExcludeInheritOnly]
    [-Right <FileSystemRights>]
    [<CommonParameters>]
```

## Description

The `Get-OZOAclWriter` function reads the access control list (ACL) of a file or folder, or takes one that you supply, and returns an object for each account that an Allow entry gives a write-type right. By default, these rights count as writing: WriteData, AppendData, WriteExtendedAttributes, DeleteSubdirectoriesAndFiles, WriteAttributes, Delete, ChangePermissions, TakeOwnership, GENERIC_ALL and GENERIC_WRITE. Inherited entries are included.

These accounts are never returned:

| Account | Security identifier (SID) | Why |
|---------|---------------------------|-----|
| Administrators | S-1-5-32-544 | Trusted |
| SYSTEM | S-1-5-18 | Trusted |
| CREATOR OWNER | S-1-3-0 | Only stands in for the creator of each new item |
| OWNER RIGHTS | S-1-3-4 | Limits an owner's rights; counted for the owner instead |

Deny entries are ignored rather than subtracted.

The owner of the file or folder, if it isn't Administrators or SYSTEM, is returned too when it can write. An owner can always change the permissions (ChangePermissions), unless an OWNER RIGHTS entry applies to the item itself; then the owner has only the rights that the OWNER RIGHTS Allow entries grant.

Each account is returned once, in the order of the entries, and an owner that no entry lets write comes last. Each object has two properties:

- `Sid`: the account's SID, such as `S-1-5-32-545`.
- `Name`: the account name in the system's language, such as `BUILTIN\Users`, or the SID if it can't be translated.

Three parameters narrow the check: `IdentityFilter` returns only the listed SIDs; `ExcludeInheritOnly` ignores entries that apply only to the items inside a folder, not to the folder itself; and `Right` sets a different group of rights that count as writing.

If the access control list can't be read, including when the path doesn't exist, the function raises the error, which stops it. The function runs only on Windows; on other operating systems it raises a `PlatformNotSupportedException`.

## Examples

### Example 1: Find who can change a folder

```powershell
Get-OZOAclWriter -LiteralPath $env:ProgramData
```

```Output
Sid          Name
---          ----
S-1-5-32-545 BUILTIN\Users
```

This command returns each account, other than Administrators and SYSTEM, that can change the ProgramData folder or the items in it. On a default Windows installation, Users can create files and folders there.

### Example 2: Check only broad groups, and only the folder itself

```powershell
Get-OZOAclWriter -AclObject (Get-Acl -LiteralPath $env:ProgramData) -IdentityFilter "S-1-5-32-545", "S-1-5-11", "S-1-1-0", "S-1-5-4" -ExcludeInheritOnly | Select-Object -ExpandProperty Name
```

```Output
BUILTIN\Users
```

This command returns the names of the broad groups (Users, Authenticated Users, Everyone and INTERACTIVE) that can change the ProgramData folder itself.

### Example 3: Count only some rights as writing

```powershell
Get-OZOAclWriter -LiteralPath "C:\Builds\Staging" -Right "WriteData, AppendData, ChangePermissions, TakeOwnership"
```

This command returns only the accounts that can create files or folders in Staging, change its permissions or take ownership of it. Accounts that can only delete items or change their attributes aren't returned.

## Parameters

### -AclObject

Specifies an access control list to inspect, such as the output of `Get-Acl`, instead of reading one from a path.

#### Parameter properties

| | |
|---|---|
| Type: | FileSystemSecurity |
| Default value: | None |
| Supports wildcards: | False |
| DontShow: | False |

#### Parameter sets

AclObject

| | |
|---|---|
| Position: | Named |
| Mandatory: | True |
| Value from pipeline: | False |
| Value from pipeline by property name: | False |
| Value from remaining arguments: | False |

### -ExcludeInheritOnly

Ignores entries that apply only to the items inside a folder (inherit-only entries), so that only entries that apply to the file or folder itself count.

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

### -IdentityFilter

Specifies the SIDs to report, such as S-1-5-32-545 (Users), S-1-5-11 (Authenticated Users), S-1-1-0 (Everyone) and S-1-5-4 (INTERACTIVE). Accounts with other SIDs aren't returned. Administrators, SYSTEM, CREATOR OWNER and OWNER RIGHTS are never returned, even if they are listed.

#### Parameter properties

| | |
|---|---|
| Type: | String[] |
| Default value: | None |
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

Specifies the path of the file or folder whose access control list to read. Characters such as `[` and `]` are taken literally. You can pipe paths, or objects with a `PSPath` property such as the output of `Get-ChildItem`, to this parameter.

#### Parameter properties

| | |
|---|---|
| Type: | String |
| Default value: | None |
| Supports wildcards: | False |
| DontShow: | False |
| Aliases: | PSPath |

#### Parameter sets

LiteralPath

| | |
|---|---|
| Position: | Named |
| Mandatory: | True |
| Value from pipeline: | True |
| Value from pipeline by property name: | True |
| Value from remaining arguments: | False |

### -Right

Specifies the rights that count as writing, instead of the default set; for example `"WriteData, AppendData, ChangePermissions, TakeOwnership"`. An entry counts if it grants any of them. The owner's built-in right counts only if `Right` includes ChangePermissions.

#### Parameter properties

| | |
|---|---|
| Type: | FileSystemRights |
| Default value: | WriteData, AppendData, WriteExtendedAttributes, DeleteSubdirectoriesAndFiles, WriteAttributes, Delete, ChangePermissions, TakeOwnership, GENERIC_ALL, GENERIC_WRITE |
| Accepted values: | ReadData, ListDirectory, WriteData, CreateFiles, AppendData, CreateDirectories, ReadExtendedAttributes, WriteExtendedAttributes, ExecuteFile, Traverse, DeleteSubdirectoriesAndFiles, ReadAttributes, WriteAttributes, Write, Delete, ReadPermissions, Read, ReadAndExecute, Modify, ChangePermissions, TakeOwnership, Synchronize, FullControl |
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

### CommonParameters

This function supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_commonparameters).

## Inputs

### System.String

You can pipe a path to this function.

### System.IO.FileSystemInfo

You can pipe objects that have a `PSPath` property, such as the output of `Get-ChildItem`, to this function.

## Outputs

### OZOAclWriter

This function returns a `PSCustomObject` with the type name `OZOAclWriter`, and `Sid` and `Name` properties, for each account that can change the item.

## Notes

- Translating a domain account's SID to a name can ask a domain controller, which takes time if one can't be reached.
- The function reports what the entries allow. It doesn't work out effective access, so a Deny entry doesn't hide an account.
- The result describes the permissions at the moment they were read.

## Related Links

- [Test-OZOAdminOnlyAcl](Test-OZOAdminOnlyAcl.md)
- [Get-OZOReparsePoint](Get-OZOReparsePoint.md)
- [OZOFiles module](../README.md)
