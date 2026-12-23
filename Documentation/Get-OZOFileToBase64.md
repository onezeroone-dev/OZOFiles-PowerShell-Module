# Get-OZOFileToBase64

Module: [OZOFiles](../README.md)

Converts the contents of a file to a Base64 string.

## Syntax

### Path (Default)

```Syntax
Get-OZOFileToBase64
    [-Path] <String>
    [-WhatIf]
    [-Confirm]
    [<CommonParameters>]
```

### LiteralPath

```Syntax
Get-OZOFileToBase64
    -LiteralPath <String>
    [-WhatIf]
    [-Confirm]
    [<CommonParameters>]
```

## Description

The `Get-OZOFileToBase64` function reads a file and returns its contents as a Base64 string. Base64 is a way of writing any data, such as an image or a program, as plain text, so that it can be stored in a script or a text field.

If the path doesn't exist, is a folder, matches more than one item, or names a file that can't be read, the function returns the string `File not found` instead. That string isn't valid Base64, because it contains spaces, so it can't be mistaken for a result. An empty file returns an empty string.

The function returns one string for each path piped to it. Relative paths and PowerShell drive paths are accepted.

## Examples

### Example 1: Convert a file to Base64

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Force
Set-Content -Path (Join-Path -Path $Folder.FullName -ChildPath "example.txt") -Value "OZO"
Get-OZOFileToBase64 -Path (Join-Path -Path $Folder.FullName -ChildPath "example.txt")
```

```Output
T1pPDQo=
```

These commands create a file that holds the text `OZO` and a line break, and then convert it to Base64. To remove the example folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse`.

### Example 2: Convert several files from the pipeline

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Force
Set-Content -Path (Join-Path -Path $Folder.FullName -ChildPath "example.txt") -Value "OZO"
(Join-Path -Path $Folder.FullName -ChildPath "example.txt"), (Join-Path -Path $Folder.FullName -ChildPath "missing.txt") | Get-OZOFileToBase64
```

```Output
T1pPDQo=
File not found
```

These commands pipe two paths to the function: one for a file that exists, and one for a file that doesn't. To remove the example folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse`.

### Example 3: Check the result before using it

```powershell
$Base64 = Get-OZOFileToBase64 -Path "C:\NoSuchFile.txt"
If ($Base64 -eq "File not found") { "The file couldn't be read." }
```

```Output
The file couldn't be read.
```

These commands check for the `File not found` string before using the result.

### Example 4: Convert a file whose name contains brackets

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Force
Set-Content -LiteralPath (Join-Path -Path $Folder.FullName -ChildPath "report [1].txt") -Value "OZO"
Get-OZOFileToBase64 -LiteralPath (Join-Path -Path $Folder.FullName -ChildPath "report [1].txt")
```

```Output
T1pPDQo=
```

These commands create a file named `report [1].txt` and convert it to Base64. `LiteralPath` takes `[` and `]` literally; with `Path`, they would be read as wildcard characters. To remove the example folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse`.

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

### -LiteralPath

Specifies the path of the file to convert. Characters such as `[` and `]` are taken literally. You can't pipe objects to this parameter.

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

### -Path

Specifies the path of the file to convert. Characters such as `[` and `]` are wildcard characters. You can pipe a path to this parameter.

#### Parameter properties

| | |
|---|---|
| Type: | String |
| Default value: | None |
| Supports wildcards: | True |
| DontShow: | False |

#### Parameter sets

Path

| | |
|---|---|
| Position: | 0 |
| Mandatory: | True |
| Value from pipeline: | True |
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

### System.String

You can pipe a path to this function.

## Outputs

### System.String

This function returns the Base64 string, or `File not found`.

## Notes

- The whole file is read into memory, and the Base64 string is about a third larger than the file, so this function suits small and medium-sized files.
- Use `-Verbose` to see why a path returned `File not found`.
- To write the string back to a file, use [Set-OZOBase64ToFile](Set-OZOBase64ToFile.md).
- Characters such as `[` and `]` in `Path` are wildcard characters, so a file whose name contains them may return `File not found`. Use `LiteralPath` to take them literally.

## Related Links

- [Set-OZOBase64ToFile](Set-OZOBase64ToFile.md)
- [OZOFiles module](../README.md)
