# Test-OZOPath

Module: [OZOFiles](../README.md)

Determines whether a path exists and is readable, or is writable.

## Syntax

### Default (Default)

```Syntax
Test-OZOPath
    [-Path] <String>
    [-Writable]
    [-WhatIf]
    [-Confirm]
    [<CommonParameters>]
```

## Description

The `Test-OZOPath` function returns True if a path exists and is readable, and otherwise False. With the `Writable` parameter, it returns True if the path is writable instead.

The function is meant for folders:

- **Readable** means that the folder holds at least one item that isn't hidden. An empty folder returns False.
- **Writable** means that a temporary file with a random name could be created in the folder. The system deletes the file as soon as it is closed, so nothing is left behind, even in a folder where files can be created but not deleted.

For a file, the results don't match the file's real access; see [Known issues](#known-issues).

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
Set-Content -Path (Join-Path -Path $Folder.FullName -ChildPath "example.txt") -Value "OZO"
Test-OZOPath -Path $Folder.FullName
```

```Output
True
```

These commands put a file in the example folder, and then check that the folder is readable. Without the file, the result would be False; see [Known issues](#known-issues). To remove the example folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse`.

### Example 3: Check several paths from the pipeline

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

### -Path

Specifies the path to test. You can pipe a path to this parameter.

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
| Value from pipeline: | True |
| Value from pipeline by property name: | False |
| Value from remaining arguments: | False |

### -WhatIf

Shows what would happen if the function runs. With `Writable`, the function creates no temporary file and returns False.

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

You can pipe a path to this function.

## Outputs

### System.Boolean

This function returns True if the path is readable (or, with `Writable`, writable), and otherwise False.

## Notes

- Testing a folder with `Writable` creates a temporary file in it, which the system deletes as soon as it is closed; this updates the folder's last write time. Without `Writable`, the function writes nothing.
- Don't run it in an elevated session against a folder that other users can write to: a link or junction that someone places there can redirect the write to another location.
- A script that runs with `-WhatIf` and needs a real answer can pass `-WhatIf:$false` to this function, as in `Test-OZOPath -Path $Folder -Writable -WhatIf:$false`.

### Known issues

These results are wrong or surprising, but are kept unchanged for now, because existing scripts may rely on them. Use the function on folders, and use other checks for files.

| Path | Without `Writable` | With `Writable` |
|------|--------------------|-----------------|
| A file that isn't read-only | True | False, although the file can be written |
| A read-only file | False, although the file can be read | True, although the file can't be written |
| An empty folder, or one that holds only hidden items | False, although the folder can be read | Correct |

- With `WhatIf`, `Writable` returns False, because the temporary file isn't created.
- Characters such as `[` and `]` in `Path` are treated as wildcard characters, so a path whose name contains them may not be found, and returns False.

## Related Links

- [Get-OZOFileIsLocked](Get-OZOFileIsLocked.md)
- [Set-OZOBase64ToFile](Set-OZOBase64ToFile.md)
- [OZOFiles module](../README.md)
