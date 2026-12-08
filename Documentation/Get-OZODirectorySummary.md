# Get-OZODirectorySummary

Module: [OZOFiles](../README.md)

Gets a summary of a folder and everything under it.

## Syntax

### Default (Default)

```Syntax
Get-OZODirectorySummary
    [[-LongLength] <Int32>]
    [-Path] <String>
    [<CommonParameters>]
```

## Description

The `Get-OZODirectorySummary` function returns an [OZODirectorySummary](OZODirectorySummary.md) object that summarises a folder and everything under it:

- the total size of its files, in bytes;
- the newest last write time of the folder and the items under it;
- the items whose full path has at least `LongLength` characters;
- the items that couldn't be read, each with the error;
- the security identifiers (SIDs) in the access rules of the folder, and in the explicit (not inherited) access rules of the items under it.

Hidden and system items are skipped.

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

## Parameters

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

Specifies the folder to summarise.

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
- `objectSIDs` holds SIDs, which identify people and groups in your directory. Treat the object like any other report that names people.
- Folders under `Path` that can't be listed are written to the error stream and skipped, rather than added to `problemPaths`.

### Known issues

- If an access rule on the folder itself names an identity that can't be translated to a SID, such as `ALL APPLICATION PACKAGES` on folders under `Program Files` or `Windows`, the function writes a `MethodInvocationException` error ("Some or all identity references could not be translated") and returns no object. An item under the folder with such an explicit rule is added to `problemPaths` instead. A fix is being considered.

These results are kept unchanged for now, so that existing scripts keep working:

- Hidden and system items are skipped, so they aren't counted in `totalSizeBytes`, `longPaths` or `objectSIDs`.
- Characters such as `[` and `]` in `Path` are treated as wildcard characters, so a folder whose name contains them may not be found.

## Related Links

- [OZODirectorySummary class](OZODirectorySummary.md)
- [Get-OZOChildWriteTime](Get-OZOChildWriteTime.md)
- [OZOFiles module](../README.md)
