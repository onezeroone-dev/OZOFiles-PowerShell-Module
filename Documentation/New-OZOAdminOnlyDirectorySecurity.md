# New-OZOAdminOnlyDirectorySecurity

Module: [OZOFiles](../README.md)

Creates an access control list for a folder that only Administrators and SYSTEM can use.

## Syntax

### Default (Default)

```Syntax
New-OZOAdminOnlyDirectorySecurity
    [<CommonParameters>]
```

## Description

The `New-OZOAdminOnlyDirectorySecurity` function returns a new `DirectorySecurity` object, in memory only. An access control list (ACL) is the list of permissions on a file or folder. This one:

- is owned by Administrators (S-1-5-32-544);
- blocks inheritance from the parent folder, without copying the inherited entries;
- gives Administrators and SYSTEM (S-1-5-18) full control of the folder, its subfolders and files, and nobody else any access.

The function changes nothing on the system. Apply the list with [New-OZODirectoryWithSecurity](New-OZODirectoryWithSecurity.md) when you create a folder, or with `Set-Acl`. Applying it needs an elevated session, because only an administrator can make Administrators the owner.

The function runs only on Windows; on other operating systems it raises a `PlatformNotSupportedException`.

## Examples

### Example 1: Create a folder that only administrators can use

```powershell
New-OZODirectoryWithSecurity -LiteralPath "C:\Builds\Staging" -Security (New-OZOAdminOnlyDirectorySecurity)
```

This command, run elevated, creates the Staging folder so that only Administrators and SYSTEM can use it from the moment it exists.

### Example 2: Replace the permissions of an existing folder

```powershell
Set-Acl -LiteralPath "C:\Builds\Staging" -AclObject (New-OZOAdminOnlyDirectorySecurity)
```

This command, run elevated, replaces the permissions and owner of an existing folder. See [Notes](#notes) for what it doesn't change.

### Example 3: Check the list

```powershell
Test-OZOAdminOnlyAcl -AclObject (New-OZOAdminOnlyDirectorySecurity)
```

```Output
True
```

This command confirms that the new list lets only Administrators and SYSTEM in.

## Parameters

### CommonParameters

This function supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_commonparameters).

## Inputs

### None

You can't pipe objects to this function.

## Outputs

### System.Security.AccessControl.DirectorySecurity

This function returns the access control list.

## Notes

- Applied with `Set-Acl` to a folder that already exists, the new list doesn't remove any explicit entries from the files and folders already inside it.
- In a session that isn't elevated, applying the list fails with an error that says the security ID may not be assigned as the owner. `New-OZODirectoryWithSecurity` then creates no folder.

## Related Links

- [New-OZODirectoryWithSecurity](New-OZODirectoryWithSecurity.md)
- [Test-OZOAdminOnlyAcl](Test-OZOAdminOnlyAcl.md)
- [OZOFiles module](../README.md)
