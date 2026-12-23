# Test-OZOPath

Module: [OZOFiles](../README.md)

Determines whether a path exists and is readable, or is writable.

## Syntax

### Path (Default)

```Syntax
Test-OZOPath
    [-Path] <String>
    [-Writable]
    [-WhatIf]
    [-Confirm]
    [<CommonParameters>]
```

### LiteralPath

```Syntax
Test-OZOPath
    -LiteralPath <String>
    [-Writable]
    [-WhatIf]
    [-Confirm]
    [<CommonParameters>]
```

## Description

The `Test-OZOPath` function returns True if a path exists and is readable, and otherwise False. With the `Writable` parameter, it returns True if the path is writable instead.

For a folder:

- **Readable** means that the folder's contents can be listed, even if it's empty or holds only hidden items.
- **Writable** means that a temporary file with a random name could be created in the folder. The system deletes the file as soon as it is closed, so nothing is left behind, even in a folder where files can be created but not deleted. The file never replaces an existing one.

For a file:

- **Readable** means that the file can be opened for reading, and **writable** that it can be opened for writing. A read-only file is readable but not writable.
- The function opens the file and closes it at once, without reading or writing anything, and creates nothing beside it.
- A file that another program holds open without sharing is neither readable nor writable.

The function returns one Boolean for each path piped to it.

## Examples

### Example 1: Check that a folder is writable

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Force
Test-OZOPath -Path $Folder.FullName -Writable
```

```Output
True
```

These commands create a folder in the temporary folder, and then check that a file can be created in it. To remove the example folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse`.

### Example 2: Check that a folder is readable

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Force
Test-OZOPath -Path $Folder.FullName
```

```Output
True
```

These commands check that the example folder is readable. An empty folder is readable. To remove the example folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse`.

### Example 3: Check a read-only file

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Force
Set-Content -Path (Join-Path -Path $Folder.FullName -ChildPath "example.txt") -Value "OZO"
$File = Get-Item -LiteralPath (Join-Path -Path $Folder.FullName -ChildPath "example.txt")
$File.IsReadOnly = $true
Test-OZOPath -Path $File.FullName
Test-OZOPath -Path $File.FullName -Writable
```

```Output
True
False
```

These commands create a file, make it read-only, and then check it: it can be read, but not written. To remove the example folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse -Force`; `-Force` is needed for the read-only file.

### Example 4: Check a folder whose name contains brackets

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "Lab [1]") -Force
Test-OZOPath -LiteralPath $Folder.FullName -Writable
```

```Output
True
```

These commands create a folder named `Lab [1]` in the temporary folder, and then check that a file can be created in it. `LiteralPath` takes `[` and `]` literally; `Path` would read them as wildcard characters. To remove the folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "Lab [1]") -Recurse`.

### Example 5: Check several paths from the pipeline

```powershell
$env:TEMP, "C:\NoSuchFolder" | Test-OZOPath -Writable
```

```Output
True
False
```

This command returns one result for each path: True for the temporary folder, and False for a folder that doesn't exist.

## Parameters

### -Confirm

Prompts you for confirmation before running the function. With `Writable`, it asks once before creating its temporary file, which the system deletes as soon as it is closed.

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

Specifies the path to test. Characters such as `[` and `]` are taken literally. You can't pipe objects to this parameter.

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

Specifies the path to test. Characters such as `[` and `]` are wildcard characters. You can pipe a path to this parameter.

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

Has no effect on the result; it's kept so that scripts written for earlier versions keep working. With `Writable`, the function still creates its temporary file in a folder, because the file never replaces an existing one and the system deletes it as soon as it is closed.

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

### -Writable

Tests whether the path is writable, instead of whether it is readable.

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

You can pipe a path to this function. Piped objects bind to `Path`.

## Outputs

### System.Boolean

This function returns True if the path is readable (or, with `Writable`, writable), and otherwise False.

## Notes

- Testing a folder with `Writable` creates a temporary file in it, which the system deletes as soon as it is closed; this updates the folder's last write time. Without `Writable`, and for a file, the function writes nothing.
- Don't run it in an elevated session against a folder that other users can write to: a link or junction that someone places there can redirect the write to another location.
- Characters such as `[` and `]` in `Path` are wildcard characters. Use `LiteralPath` to take them literally, or escape them with `[WildcardPattern]::Escape`.
- Version 1.4.0 changed three results: a file is now opened to test its real access (before, a read-only file read as writable and not readable, and other files as readable and not writable); an empty folder, or one that holds only hidden items, is now readable; and `WhatIf` no longer makes `Writable` return False. See the [change log](../CHANGELOG.md).
- With `Writable`, a path outside the file system, such as `Variable:\X[1]` or `HKCU:\X[1]`, returns False and creates nothing. Before version 1.4.0, it could create the temporary file in the process's working directory and return True.

### Known issues

- With `Path`, a folder whose name contains `[` and `]` and isn't escaped, such as `Lab [1]`, isn't found, so it isn't readable; but `Writable` can still return True, because the temporary file's path is taken literally. Objects piped from `Get-ChildItem` bind to `Path`, so the same applies to them. This is kept unchanged so that existing scripts keep working; use `LiteralPath` for such names.

## Related Links

- [Get-OZOFileIsLocked](Get-OZOFileIsLocked.md)
- [Set-OZOBase64ToFile](Set-OZOBase64ToFile.md)
- [OZOFiles module](../README.md)
