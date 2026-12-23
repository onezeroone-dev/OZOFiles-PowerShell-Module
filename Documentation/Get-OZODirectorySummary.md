# Get-OZODirectorySummary

Module: [OZOFiles](../README.md)

Gets a summary of a folder and everything under it.

## Syntax

### Path (Default)

```Syntax
Get-OZODirectorySummary
    [[-LongLength] <Int32>]
    [-Path] <String>
    [-Force]
    [<CommonParameters>]
```

### LiteralPath

```Syntax
Get-OZODirectorySummary
    [[-LongLength] <Int32>]
    -LiteralPath <String>
    [-Force]
    [<CommonParameters>]
```

## Description

The `Get-OZODirectorySummary` function returns an [OZODirectorySummary](OZODirectorySummary.md) object that summarises a folder and everything under it:

- the total size of its files, in bytes;
- the newest last write time of the folder and the items under it;
- the items whose full path has at least `LongLength` characters;
- the items that couldn't be read, each with the error;
- the security identifiers (SIDs) in the access rules of the folder, and in the explicit (not inherited) access rules of the items under it.

Hidden items are skipped unless you use the `Force` parameter, which also accepts a hidden folder as the path. System items that aren't hidden are always included.

Check the object's `Validates` property first. If it is False, the path doesn't exist or can't be read, an Error event naming the path was written to the event log, and the other properties keep their default values.

## Examples

### Example 1: Summarise a folder

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Force
Set-Content -Path (Join-Path -Path $Folder.FullName -ChildPath "example.txt") -Value "OZO"
Get-OZODirectorySummary -Path $Folder.FullName
```

```Output
Validates            : True
newestChildWriteTime : 12/8/2026 2:05:31 PM
longLength           : 256
totalSizeBytes       : 5
Path                 : C:\Users\Example\AppData\Local\Temp\OZOFiles-Docs-Example
longPaths            : {}
problemPaths         : {}
objectSIDs           : {S-1-5-18, S-1-5-32-544, S-1-5-21-1111111111-2222222222-3333333333-1001}
```

These commands create a folder with one 5-byte file in the temporary folder, and then summarise it. Your path, date and SIDs will differ. To remove the example folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse`.

### Example 2: List the long paths in a folder

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Force
Set-Content -Path (Join-Path -Path $Folder.FullName -ChildPath "a-file-with-a-rather-long-name-for-this-example.txt") -Value "OZO"
(Get-OZODirectorySummary -Path $Folder.FullName -LongLength 80).longPaths | Select-Object -ExpandProperty FullName
```

```Output
C:\Users\Example\AppData\Local\Temp\OZOFiles-Docs-Example\a-file-with-a-rather-long-name-for-this-example.txt
```

These commands add a file with a long name to the example folder, and then list the items whose full path has 80 characters or more. To remove the example folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse`.

### Example 3: Check whether a summary validates

```powershell
(Get-OZODirectorySummary -Path "C:\NoSuchFolder").Validates
```

```Output
False
```

This command returns False, because the folder doesn't exist. The function also writes an Error event that contains the path to the event log.

### Example 4: Summarise a folder whose name contains brackets, with its hidden items

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "Lab [1]") -Force
Set-Content -LiteralPath (Join-Path -Path $Folder.FullName -ChildPath "hidden.txt") -Value "OZO"
(Get-Item -LiteralPath (Join-Path -Path $Folder.FullName -ChildPath "hidden.txt")).Attributes = "Hidden"
(Get-OZODirectorySummary -LiteralPath $Folder.FullName).totalSizeBytes
(Get-OZODirectorySummary -LiteralPath $Folder.FullName -Force).totalSizeBytes
```

```Output
0
5
```

These commands create a folder named `Lab [1]` with one hidden 5-byte file, and then summarise it twice. `LiteralPath` takes `[` and `]` literally. Without `Force`, the hidden file is skipped; with it, the file is counted. To remove the folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "Lab [1]") -Recurse -Force`.

## Parameters

### -Force

Includes hidden items under the folder, and accepts a hidden folder as the path, as `Get-Item -Force` does. Without it, hidden items are skipped, and a hidden folder given as the path is treated as one that doesn't exist. System items that aren't hidden are included either way.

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

Specifies the folder to summarise. Characters such as `[` and `]` are taken literally.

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

### -LongLength

Specifies the number of characters from which a full path counts as long. The default is 256.

#### Parameter properties

| | |
|---|---|
| Type: | Int32 |
| Default value: | 256 |
| Supports wildcards: | False |
| DontShow: | False |

#### Parameter sets

(All)

| | |
|---|---|
| Position: | 0 |
| Mandatory: | False |
| Value from pipeline: | False |
| Value from pipeline by property name: | False |
| Value from remaining arguments: | False |

### -Path

Specifies the folder to summarise. Characters such as `[` and `]` are wildcard characters.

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
| Position: | 1 |
| Mandatory: | True |
| Value from pipeline: | False |
| Value from pipeline by property name: | False |
| Value from remaining arguments: | False |

### CommonParameters

This function supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_commonparameters).

## Inputs

### None

You can't pipe objects to this function.

## Outputs

### OZODirectorySummary

This function returns an [OZODirectorySummary](OZODirectorySummary.md) object.

## Notes

- Name the `Path` parameter. `LongLength` comes first by position, so `Get-OZODirectorySummary C:\Temp` tries to use the path as the length and fails.
- The function only reads; it never writes to the folder it summarises.
- When the path doesn't exist or can't be read, an Error event that contains the path is written through [OZOLogger](https://github.com/onezeroone-dev/OZOLogger-PowerShell-Module/blob/main/README.md): to the One Zero One provider when it is available, and otherwise to the Microsoft-Windows-PowerShell provider with event ID 4100. Paths can contain user names; see [Logging](../README.md#logging).
- `objectSIDs` holds SIDs, which identify people and groups in your directory, and the path properties can contain user names. Treat the object like any other report about people.
- Folders under the folder that can't be listed are written to the error stream and skipped, rather than added to `problemPaths`.
- Without `Force`, hidden items aren't counted in `totalSizeBytes`, `longPaths` or `objectSIDs`, and aren't reported as problem paths.
- Characters such as `[` and `]` in `Path` are wildcard characters, so a folder whose name contains them may not be found. Use `LiteralPath` to take them literally.

## Related Links

- [OZODirectorySummary class](OZODirectorySummary.md)
- [Get-OZOChildWriteTime](Get-OZOChildWriteTime.md)
- [OZOFiles module](../README.md)
