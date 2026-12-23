# Test-OZOZoneIdentifier

Module: [OZOFiles](../README.md)

Determines whether a file is marked as downloaded from the internet or another computer.

## Syntax

### Default (Default)

```Syntax
Test-OZOZoneIdentifier
    [-LiteralPath] <String>
    [<CommonParameters>]
```

## Description

The `Test-OZOZoneIdentifier` function returns True if the file has a `Zone.Identifier` alternate data stream, and otherwise False. An alternate data stream is extra, hidden content attached to a file. Web browsers and other programs add the `Zone.Identifier` stream, known as the "Mark of the Web", to a file that came from the internet or another computer.

The function also returns False if the path doesn't exist or the file can't be read, so treat False as "no mark found", not as proof that the file was made on this computer. It checks only whether the stream exists, not what it contains, and changes nothing.

The function returns one Boolean for each path piped to it. It runs only on Windows; on other operating systems it raises a `PlatformNotSupportedException`.

## Examples

### Example 1: Check a file before and after it is marked

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Force
$File = Join-Path -Path $Folder.FullName -ChildPath "example.txt"
Set-Content -Path $File -Value "OZO"
Test-OZOZoneIdentifier -LiteralPath $File
Set-Content -LiteralPath $File -Stream "Zone.Identifier" -Value "[ZoneTransfer]", "ZoneId=3"
Test-OZOZoneIdentifier -LiteralPath $File
```

```Output
False
True
```

These commands create a file in the temporary folder and check it, then add the mark that a web browser adds to a download (zone 3 is the internet), and check it again. To remove the example folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse`.

### Example 2: List the downloaded files in a folder

```powershell
Get-ChildItem -LiteralPath (Join-Path -Path $env:USERPROFILE -ChildPath "Downloads") -File | Where-Object { Test-OZOZoneIdentifier -LiteralPath $_.FullName }
```

This command lists the files in the Downloads folder that are marked as downloaded.

## Parameters

### -LiteralPath

Specifies the path of the file to check. Characters such as `[` and `]` are taken literally. You can pipe paths, or objects with a `PSPath` property such as the output of `Get-ChildItem`, to this parameter.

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

### CommonParameters

This function supports the common parameters: -Debug, -ErrorAction, -ErrorVariable, -InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable, -Verbose, -WarningAction, and -WarningVariable. For more information, see [about_CommonParameters](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_commonparameters).

## Inputs

### System.String

You can pipe a path to this function.

### System.IO.FileInfo

You can pipe objects that have a `PSPath` property, such as the output of `Get-ChildItem`, to this function.

## Outputs

### System.Boolean

This function returns True if the file has a `Zone.Identifier` stream, and otherwise False.

## Notes

- `Unblock-File` removes the mark. A file copied to a file system without alternate data streams, such as FAT32, loses it.
- The function fails open: a file that can't be read returns False. Use it to add a warning, not as a security check: anyone who can change a file can remove its mark, so never base a decision to trust a file on it. With `-Verbose`, it writes the reason for each False.
- In Windows PowerShell 5.1, a missing path that contains `[` or `]`, such as `missing [1].txt`, returns False. Before version 1.4.0, it returned True, as if the file were marked as downloaded.

## Related Links

- [Unblock-File](https://learn.microsoft.com/powershell/module/microsoft.powershell.utility/unblock-file)
- [OZOFiles module](../README.md)
