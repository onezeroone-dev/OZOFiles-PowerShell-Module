# Get-OZOReparsePoint

Module: [OZOFiles](../README.md)

Gets the junctions, symbolic links and other reparse points at a path, and optionally above and under it.

## Syntax

### Default (Default)

```Syntax
Get-OZOReparsePoint
    [-LiteralPath] <String>
    [-Ancestors]
    [-Recurse]
    [<CommonParameters>]
```

## Description

The `Get-OZOReparsePoint` function returns the full path of each reparse point it finds. A reparse point is a file or folder that Windows redirects or handles specially: a junction, a symbolic link, a mount point, or another kind, such as a cloud placeholder file. A link can send a write to somewhere other than the path suggests, so a script that writes with administrator rights should check for them first.

The function checks:

- the item at `LiteralPath`, always;
- with `Ancestors`, each parent folder up to the root, nearest first. The parents come from the text of the path, so a link along the way isn't followed;
- with `Recurse`, everything under the item if it is a folder that isn't itself a reparse point, hidden and system items included. The function never enters a reparse point, so a junction loop or a link that leads elsewhere is never followed.

The paths are returned in that order, each as soon as it is found, so `Select-Object -First 1` stops the search early. If nothing is a reparse point, the function returns nothing.

The function fails closed: if any entry it checks can't be read, it raises the original .NET exception, which stops it, so that "can't tell" is never taken for "no link". This includes when `LiteralPath` or a parent doesn't exist (`System.IO.FileNotFoundException` or `System.IO.DirectoryNotFoundException`) and when a folder can't be listed (`System.UnauthorizedAccessException`). Relative paths are resolved against the current PowerShell location. A path outside the file system, such as `HKCU:\`, raises a `System.ArgumentException`.

The function runs only on Windows; on other operating systems it raises a `PlatformNotSupportedException`.

## Examples

### Example 1: Find a junction under a folder

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Force
$Target = New-Item -ItemType Directory -Path (Join-Path -Path $Folder.FullName -ChildPath "Target") -Force
$null = New-Item -ItemType Junction -Path (Join-Path -Path $Folder.FullName -ChildPath "Link") -Target $Target.FullName
Get-OZOReparsePoint -LiteralPath $Folder.FullName -Recurse
```

```Output
C:\Users\Example\AppData\Local\Temp\OZOFiles-Docs-Example\Link
```

These commands create a folder with a junction named Link in it, and then find the junction. To remove the example folder afterwards, remove the junction first, so that nothing is deleted through it: run `(Get-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example\Link")).Delete()`, and then `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse`.

### Example 2: Check a folder, its parents and everything under it

```powershell
Get-OZOReparsePoint -LiteralPath "C:\Builds\Staging" -Ancestors -Recurse
```

This command returns the path of each junction or link that is the Staging folder, one of its parents, or anything under it. It returns nothing if there are none.

### Example 3: Stop at the first reparse point

```powershell
Get-OZOReparsePoint -LiteralPath "C:\Builds" -Recurse | Select-Object -First 1
```

This command returns the first reparse point it finds under `C:\Builds`, and stops searching.

### Example 4: Treat a missing path as not linked

```powershell
Try {
    [Boolean] $IsLinked = @(Get-OZOReparsePoint -LiteralPath $Path).Count -gt 0
} Catch [System.IO.FileNotFoundException], [System.IO.DirectoryNotFoundException] {
    [Boolean] $IsLinked = $false
}
```

These commands treat a path where nothing exists as not linked, while any other failure, such as access denied, still stops the script.

## Parameters

### -Ancestors

Also checks each parent folder of the item, up to the root.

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

Specifies the path of the item to check. A relative path is resolved against the current PowerShell location, and characters such as `[` and `]` are taken literally. You can pipe paths, or objects with a `PSPath` property such as the output of `Get-ChildItem`, to this parameter.

#### Parameter properties

| | |
|---|---|
| Type: | String |
| Default value: | None |
| Supports wildcards: | False |
| DontShow: | False |
| Aliases: | PSPath |

#### Parameter sets

(All)

| | |
|---|---|
| Position: | 0 |
| Mandatory: | True |
| Value from pipeline: | True |
| Value from pipeline by property name: | True |
| Value from remaining arguments: | False |

### -Recurse

Also checks everything under the item, if it is a folder that isn't itself a reparse point.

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

### System.String

You can pipe a path to this function.

### System.IO.FileSystemInfo

You can pipe objects that have a `PSPath` property, such as the output of `Get-ChildItem`, to this function.

## Outputs

### System.String

This function returns the full path of each reparse point, with no trailing separator (except for a root such as `C:\`).

## Notes

- Each entry's own attributes are read, so a link at the end of a path isn't followed.
- The check is for one moment only. An account that can write to a folder can turn an empty folder inside it into a junction at any time, so check again just before each elevated write.
- Some redirections aren't reparse points, so the function doesn't find them: hard links to files, and drive letters created with `subst` or mapped to a network share.

## Related Links

- [New-OZODirectoryWithSecurity](New-OZODirectoryWithSecurity.md)
- [Get-OZOAclWriter](Get-OZOAclWriter.md)
- [OZOFiles module](../README.md)
