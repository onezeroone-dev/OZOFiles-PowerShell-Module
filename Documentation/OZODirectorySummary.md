# OZODirectorySummary class

Module: [OZOFiles](../README.md)

Represents a summary of a folder and everything under it: size, newest write time, long paths, problem paths and security identifiers.

## Definition

```powershell
class OZODirectorySummary
```

[Get-OZODirectorySummary](Get-OZODirectorySummary.md) returns an `OZODirectorySummary` object. `Import-Module` doesn't make PowerShell classes available to the caller, so use `Get-OZODirectorySummary` rather than creating the object directly.

## Examples

### Example 1: Summarise a folder and read its properties

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Force
Set-Content -Path (Join-Path -Path $Folder.FullName -ChildPath "example.txt") -Value "OZO"
$Summary = Get-OZODirectorySummary -Path $Folder.FullName
If ($Summary.Validates -eq $true) { $Summary.totalSizeBytes; $Summary.problemPaths.Count }
```

```Output
5
0
```

These commands create a folder with one 5-byte file in the temporary folder, summarise it, and, because the summary validates, show its total size and its number of problem paths. To remove the example folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse`.

For more examples, see [Get-OZODirectorySummary](Get-OZODirectorySummary.md#examples).

## Remarks

- **Check `Validates` first.** The constructor checks that the path exists and can be read, without writing anything; an empty folder validates. If the check fails, `Validates` is False, an Error event that contains the path is written to the event log through [OZOLogger](https://github.com/onezeroone-dev/OZOLogger-PowerShell-Module/blob/main/README.md), `Path` keeps the text it was given, and every other property keeps its default value.
- **The summary is taken once.** The constructor reads the folder and everything under it when the object is created. The object doesn't change if the folder changes afterwards.
- Hidden and system items are skipped. Folders under `Path` that can't be listed are written to the error stream and skipped, rather than added to `problemPaths`.
- `objectSIDs` holds SIDs, which identify people and groups in your directory. Treat the object like any other report that names people.

### Known issues

- If an access rule on the folder itself names an identity that can't be translated to a SID, such as `ALL APPLICATION PACKAGES` on folders under `Program Files` or `Windows`, the constructor fails, and `Get-OZODirectorySummary` writes a `MethodInvocationException` error and returns no object. An item under the folder with such an explicit rule is added to `problemPaths` instead. A fix is being considered.
- Hidden and system items are skipped; this is kept unchanged for now, so that existing scripts keep working.

## Constructors

| Name | Description |
|------|-------------|
| `OZODirectorySummary(Object, Object)` | Creates a summary with a long-path length (the first argument) for a path (the second argument). `Get-OZODirectorySummary` calls it. |

## Properties

| Name | Type | Description |
|------|------|-------------|
| `longLength` | Int32 | The number of characters from which a full path counts as long. `Get-OZODirectorySummary` sets it from `LongLength`, 256 by default. |
| `longPaths` | List[FileSystemInfo] | The files and folders under `Path` whose full path has at least `longLength` characters. |
| `newestChildWriteTime` | DateTime | The newest last write time of the folder itself and the items under it. 1970-01-01 00:00:00 if the summary doesn't validate. |
| `objectSIDs` | List[String] | The unique SIDs in every access rule of the folder itself (inherited or not), and in the explicit (not inherited) access rules of the items under it. |
| `Path` | String | The full path of the folder. If the summary doesn't validate, the path as it was given. |
| `problemPaths` | List[FileSystemInfo] | The items under `Path` that couldn't be read, or whose access rules couldn't be read or translated. Each has an `ErrorMessage` property with the error. |
| `totalSizeBytes` | Int64 | The total size, in bytes, of the files under `Path`. Folders add nothing of their own. |
| `Validates` | Boolean | True if the path exists and can be read, and the summary was taken; otherwise False. |

## Methods

| Name | Description |
|------|-------------|
| `GetDirectorySummary()` | (Hidden) Reads the folder and the items under it, and sets the summary properties. The constructor calls it when the path validates. |
| `ValidateEnvironment()` | (Hidden) Returns True if the path exists and can be read, and sets `Path` to its full path; otherwise logs an Error event and returns False. |

## Related Links

- [Get-OZODirectorySummary](Get-OZODirectorySummary.md)
- [OZOFiles module](../README.md)
