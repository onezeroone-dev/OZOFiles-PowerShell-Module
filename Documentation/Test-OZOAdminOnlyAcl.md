# Test-OZOAdminOnlyAcl

Module: [OZOFiles](../README.md)

Determines whether an access control list lets only Administrators and SYSTEM in.

## Syntax

### Default (Default)

```Syntax
Test-OZOAdminOnlyAcl
    [-AclObject] <FileSystemSecurity>
    [-RequireAdminOwner]
    [<CommonParameters>]
```

## Description

The `Test-OZOAdminOnlyAcl` function returns True if an access control list (ACL) meets both of these conditions, and otherwise False:

- it blocks inheritance from the parent folder;
- every entry in it, explicit or inherited, Allow or Deny, is for Administrators (S-1-5-32-544) or SYSTEM (S-1-5-18).

By default, the function doesn't check the owner, whose built-in rights let it change the list. With `RequireAdminOwner`, it also returns False unless the owner is Administrators or SYSTEM. A protected list with no entries at all returns True.

The function returns one Boolean for each list piped to it. It runs only on Windows; on other operating systems it raises a `PlatformNotSupportedException`.

## Examples

### Example 1: Check a folder's permissions

```powershell
Get-Acl -LiteralPath "C:\Builds\Staging" | Test-OZOAdminOnlyAcl
```

This command returns True if only Administrators and SYSTEM have entries in the Staging folder's permissions, and the folder doesn't inherit from its parent.

### Example 2: Check a list before applying it

```powershell
Test-OZOAdminOnlyAcl -AclObject (New-OZOAdminOnlyDirectorySecurity)
```

```Output
True
```

This command checks the list that `New-OZOAdminOnlyDirectorySecurity` creates.

### Example 3: Check an ordinary folder

```powershell
Get-Acl -LiteralPath $env:TEMP | Test-OZOAdminOnlyAcl
```

```Output
False
```

This command returns False, because the temporary folder gives the current user access.

### Example 4: Also require an administrator owner

```powershell
Get-Acl -LiteralPath "C:\Builds\Staging" | Test-OZOAdminOnlyAcl -RequireAdminOwner
```

This command returns True only if, in addition, Administrators or SYSTEM owns the Staging folder, so that no other account can change its permissions.

## Parameters

### -AclObject

Specifies the access control list to check, such as the output of `Get-Acl` or `New-OZOAdminOnlyDirectorySecurity`. You can pipe access control lists to this parameter.

#### Parameter properties

| | |
|---|---|
| Type: | FileSystemSecurity |
| Default value: | None |
| Supports wildcards: | False |
| DontShow: | False |

#### Parameter sets

(All)

| | |
|---|---|
| Position: | 0 |
| Mandatory: | True |
| Value from pipeline: | True |
| Value from pipeline by property name: | False |
| Value from remaining arguments: | False |

### -RequireAdminOwner

Also requires the owner to be Administrators (S-1-5-32-544) or SYSTEM (S-1-5-18). A list that names no owner returns False.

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

### CommonParameters

This function supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_commonparameters).

## Inputs

### System.Security.AccessControl.FileSystemSecurity

You can pipe access control lists, such as the output of `Get-Acl` for a file or folder, to this function.

## Outputs

### System.Boolean

This function returns True if only Administrators and SYSTEM have entries and inheritance is blocked (and, with `RequireAdminOwner`, Administrators or SYSTEM is the owner), and otherwise False.

## Notes

- The result describes the list at the moment it was read. An administrator can change the permissions later.

## Related Links

- [New-OZOAdminOnlyDirectorySecurity](New-OZOAdminOnlyDirectorySecurity.md)
- [New-OZODirectoryWithSecurity](New-OZODirectoryWithSecurity.md)
- [Get-OZOAclWriter](Get-OZOAclWriter.md)
- [OZOFiles module](../README.md)
