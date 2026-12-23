# Get-OZOChildWriteTime

Module: [OZOFiles](../README.md)

Gets the newest or oldest write time of the items in a folder.

## Syntax

### Path (Default)

```Syntax
Get-OZOChildWriteTime
    [[-Path] <String>]
    [-Oldest]
    [-Force]
    [-WhatIf]
    [-Confirm]
    [<CommonParameters>]
```

### LiteralPath

```Syntax
Get-OZOChildWriteTime
    -LiteralPath <String>
    [-Oldest]
    [-Force]
    [-WhatIf]
    [-Confirm]
    [<CommonParameters>]
```

## Description

The `Get-OZOChildWriteTime` function returns the newest last write time of the files and subfolders in a folder, searching all its subfolders, or the oldest when you use the `Oldest` parameter. The folder's own write time isn't included. Hidden items are skipped unless you use the `Force` parameter, which also accepts a hidden path. System items that aren't hidden are always included.

If the path is a file, the function returns the file's own write time; a read-only file is included.

If the path doesn't exist or can't be read, or the folder has no items (or, without `Force`, only hidden items), the function returns 1970-01-01 00:00:00, with or without `Oldest`.

## Examples

### Example 1: Get the newest write time in a folder

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Force
Set-Content -Path (Join-Path -Path $Folder.FullName -ChildPath "example.txt") -Value "OZO"
Get-OZOChildWriteTime -Path $Folder.FullName
```

```Output
Tuesday, December 8, 2026 14:05:31
```

These commands create a folder with one file in the temporary folder, and then get the newest write time of the items in it, which is the time the file was written. The date and time you see are those of your own file, in your own regional format. To remove the example folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse`.

### Example 2: Get the oldest write time in a folder

```powershell
Get-OZOChildWriteTime -Path $PSHOME -Oldest
```

```Output
Monday, November 9, 2026 23:34:58
```

This command gets the oldest write time of the files and folders in the PowerShell installation folder.

### Example 3: Get the result for a folder that doesn't exist

```powershell
Get-OZOChildWriteTime -Path "C:\NoSuchFolder"
```

```Output
Thursday, January 1, 1970 00:00:00
```

This command returns 1970-01-01 00:00:00, because the folder doesn't exist.

### Example 4: Include hidden items in a folder whose name contains brackets

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "Lab [1]") -Force
Set-Content -LiteralPath (Join-Path -Path $Folder.FullName -ChildPath "hidden.txt") -Value "OZO"
(Get-Item -LiteralPath (Join-Path -Path $Folder.FullName -ChildPath "hidden.txt")).Attributes = "Hidden"
Get-OZOChildWriteTime -LiteralPath $Folder.FullName
Get-OZOChildWriteTime -LiteralPath $Folder.FullName -Force
```

```Output
Thursday, January 1, 1970 00:00:00
Tuesday, December 22, 2026 14:05:31
```

These commands create a folder named `Lab [1]` that holds only a hidden file, and then get its newest write time twice. `LiteralPath` takes `[` and `]` literally. Without `Force`, the hidden file is skipped, so the folder has no items and the function returns 1970-01-01 00:00:00; with `Force`, it returns the hidden file's write time. To remove the folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "Lab [1]") -Recurse -Force`.

## Parameters

### -Confirm

Prompts you for confirmation before running the function. The function changes nothing and never prompts, so this parameter has no effect; it's kept so that scripts written for earlier versions keep working.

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

### -Force

Includes hidden items under the folder, and accepts a hidden folder or file as the path, as `Get-Item -Force` does. Without it, hidden items are skipped, and a hidden path is treated as one that doesn't exist. System items that aren't hidden are included either way.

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

Specifies the folder to inspect. Characters such as `[` and `]` are taken literally.

#### Parameter properties

| | |
|---|---|
| Type: | String |
| Default value: | None |
| Supports wildcards: | False |
| DontShow: | False |
| Aliases: | PSPath, LP |

#### Parameter sets

LiteralPath

| | |
|---|---|
| Position: | Named |
| Mandatory: | True |
| Value from pipeline: | False |
| Value from pipeline by property name: | False |
| Value from remaining arguments: | False |

### -Oldest

Returns the oldest write time instead of the newest.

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

### -Path

Specifies the folder to inspect. The default is the current location. Characters such as `[` and `]` are wildcard characters.

#### Parameter properties

| | |
|---|---|
| Type: | String |
| Default value: | The current location |
| Supports wildcards: | True |
| DontShow: | False |

#### Parameter sets

Path

| | |
|---|---|
| Position: | 0 |
| Mandatory: | False |
| Value from pipeline: | False |
| Value from pipeline by property name: | False |
| Value from remaining arguments: | False |

### -WhatIf

Shows what would happen if the function runs. The function changes nothing, so this parameter has no effect; it's kept so that scripts written for earlier versions keep working.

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

### System.DateTime

This function returns the newest or oldest write time, or 1970-01-01 00:00:00 if the path can't be read or has no items.

## Notes

- The function only reads; it never writes to the folder it inspects.
- Folders under the folder that can't be read are written to the error stream and skipped.
- Characters such as `[` and `]` in `Path` are wildcard characters, so a folder whose name contains them may not be found. Use `LiteralPath` to take them literally.
- Version 1.4.0 changed one result: a read-only file given as the path now returns its own write time (before, 1970-01-01 00:00:00). See the [change log](../CHANGELOG.md).

### Known issues

- A folder that is empty, or (without `Force`) holds only hidden items, returns 1970-01-01 00:00:00, as a folder that doesn't exist does. This is kept unchanged so that existing scripts keep working.

## Related Links

- [Get-OZODirectorySummary](Get-OZODirectorySummary.md)
- [Test-OZOPath](Test-OZOPath.md)
- [OZOFiles module](../README.md)
