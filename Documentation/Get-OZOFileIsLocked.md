# Get-OZOFileIsLocked

Module: [OZOFiles](../README.md)

Determines whether a file is locked, so that it can't be opened for writing.

## Syntax

### Path (Default)

```Syntax
Get-OZOFileIsLocked
    [-Path] <String[]>
    [<CommonParameters>]
```

### LiteralPath

```Syntax
Get-OZOFileIsLocked
    -LiteralPath <String[]>
    [<CommonParameters>]
```

## Description

The `Get-OZOFileIsLocked` function tries to open each file for writing, closes it straight away, and returns True if the file can't be opened, which usually means that another process has it open. It returns False when the file opens, for a folder, and for a path that doesn't exist or whose item can't be read.

"Locked" means only that the file can't be opened for writing. So a read-only file returns True, although no process has it open, and so does a file that you have permission to read but not to write; for example, files in the `Windows` folder return True in a session that isn't elevated.

The function returns one Boolean for each path, in order, whether the paths come from the `Path` parameter or the pipeline.

## Examples

### Example 1: Check a file before and while it is open

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Force
$File = Join-Path -Path $Folder.FullName -ChildPath "example.txt"
Set-Content -Path $File -Value "OZO"
Get-OZOFileIsLocked -Path $File
$Stream = [System.IO.File]::Open($File, "Open", "Read", "None")
Get-OZOFileIsLocked -Path $File
$Stream.Dispose()
```

```Output
False
True
```

These commands create a file in the temporary folder and check it, then open it without sharing, as another program might, and check it again. To remove the example folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse`.

### Example 2: Check every file in a folder

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Force
Set-Content -Path (Join-Path -Path $Folder.FullName -ChildPath "one.log") -Value "1"
Set-Content -Path (Join-Path -Path $Folder.FullName -ChildPath "two.log") -Value "2"
Get-ChildItem -LiteralPath $Folder.FullName -Filter "*.log" -File | Get-OZOFileIsLocked
```

```Output
False
False
```

These commands create two log files and pipe them to the function, which returns one Boolean for each file, in the order that `Get-ChildItem` lists them. The function takes each file's path from its `FullName` property. To remove the example folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse`.

### Example 3: Check several paths at once

```powershell
Get-OZOFileIsLocked -Path "C:\NoSuchFile.txt", $env:TEMP
```

```Output
False
False
```

This command returns False for a file that doesn't exist, and False for a folder.

### Example 4: Check a file whose name contains brackets

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Force
Set-Content -LiteralPath (Join-Path -Path $Folder.FullName -ChildPath "report [1].txt") -Value "OZO"
Get-OZOFileIsLocked -LiteralPath (Join-Path -Path $Folder.FullName -ChildPath "report [1].txt")
```

```Output
False
```

These commands create a file named `report [1].txt` and check it. `LiteralPath` takes `[` and `]` literally; with `Path`, they would be read as wildcard characters. To remove the example folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse`.

## Parameters

### -LiteralPath

Specifies the paths of the files to check. Characters such as `[` and `]` are taken literally. You can't pipe objects to this parameter.

#### Parameter properties

| | |
|---|---|
| Type: | String[] |
| Default value: | None |
| Supports wildcards: | False |
| DontShow: | False |
| Aliases: | LP |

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

Specifies the paths of the files to check. Characters such as `[` and `]` are wildcard characters. You can pipe strings, or file objects such as the output of `Get-ChildItem`, to this parameter.

#### Parameter properties

| | |
|---|---|
| Type: | String[] |
| Default value: | None |
| Supports wildcards: | True |
| DontShow: | False |
| Aliases: | FullName, PSPath |

#### Parameter sets

Path

| | |
|---|---|
| Position: | 0 |
| Mandatory: | True |
| Value from pipeline: | True |
| Value from pipeline by property name: | True |
| Value from remaining arguments: | False |

### CommonParameters

This function supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_commonparameters).

## Inputs

### System.String[]

You can pipe paths to this function.

### System.IO.FileInfo

You can pipe objects that have a `FullName` or `PSPath` property, such as the output of `Get-ChildItem`, to this function.

## Outputs

### System.Boolean

This function returns True for each file that can't be opened for writing, and otherwise False.

## Notes

- Opening the file for writing doesn't change it or its write time.
- The function can't tell why a file can't be opened. True means only that it couldn't be opened for writing at that moment. To tell a read-only file from one that another process holds, check the file's `IsReadOnly` property.
- Characters such as `[` and `]` in `Path` are wildcard characters, so a file whose name contains them may not be found, and returns False. Use `LiteralPath` to take them literally.
- Objects piped to the function bind to `Path`, as in earlier versions, so their paths are read as wildcards too: a piped file whose name contains `[` or `]` may return False, or the result for a different file. For such names, pass the full names to `LiteralPath` instead, such as `Get-OZOFileIsLocked -LiteralPath (Get-ChildItem -Path $env:TEMP -File).FullName`.
- `LiteralPath` has only the alias `LP`, because `PSPath` is already an alias of `Path`.

## Related Links

- [Test-OZOPath](Test-OZOPath.md)
- [OZOFiles module](../README.md)
