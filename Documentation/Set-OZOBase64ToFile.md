# Set-OZOBase64ToFile

Module: [OZOFiles](../README.md)

Decodes a Base64 string and writes the bytes to a file.

## Syntax

### Path (Default)

```Syntax
Set-OZOBase64ToFile
    [-Base64] <String>
    [-Path] <String>
    [-WhatIf]
    [-Confirm]
    [<CommonParameters>]
```

### LiteralPath

```Syntax
Set-OZOBase64ToFile
    [-Base64] <String>
    -LiteralPath <String>
    [-WhatIf]
    [-Confirm]
    [<CommonParameters>]
```

## Description

The `Set-OZOBase64ToFile` function decodes a Base64 string and writes the bytes to a file, replacing the file if it exists. It's the reverse of [Get-OZOFileToBase64](Get-OZOFileToBase64.md).

A relative path or a bare file name is resolved against the current PowerShell location (the one `Get-Location` shows), and PowerShell drive paths are accepted. The folder must already exist.

The function writes only to ordinary file-system paths. It returns False and writes nothing for a path outside the file system (such as `HKCU:\` or `Variable:\`), a path that isn't rooted, a `\\?\` or `\\.\` device path (with either slash, so `//?/` and `//./` too), a path that names an alternate data stream (such as `file.txt:stream`: any colon other than the drive letter's), a path whose file name is a reserved device name (`CON`, `PRN`, `AUX`, `NUL`, `COM0` to `COM9`, `LPT0` to `LPT9`, or `COM` or `LPT` followed by a superscript 1, 2 or 3, in upper or lower case and with or without an extension, such as `nul.txt` or `COM1 .log`), a path that can't be resolved (such as `\??\C:\a`, or `x:ads` when there's no X: drive; with an X: drive, `x:ads` is an ordinary file named `ads` in the current folder of X:, not a stream, and is written), or a path with no folder.

The function returns:

| Result | When |
|--------|------|
| True | The file was written. |
| False | The function refuses the path (see above), the folder doesn't exist or isn't writable, or the write failed (for example, another process has the file locked, or `Path` names a folder). A failed write also writes an error. |
| No output | You used `WhatIf`, or declined `Confirm`. Nothing is checked or written. |

If `Base64` isn't a valid Base64 string, nothing is written and a `MethodInvocationException` error (wrapping a `FormatException`) is raised. Inside a `try` block, or with `-ErrorAction Stop`, the error stops the function and can be caught. Otherwise, the function writes the error and returns False. Any file already at `Path` is left unchanged.

## Examples

### Example 1: Write a Base64 string to a file

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Force
Set-OZOBase64ToFile -Base64 "T1pPDQo=" -Path (Join-Path -Path $Folder.FullName -ChildPath "decoded.txt")
Get-Content -Path (Join-Path -Path $Folder.FullName -ChildPath "decoded.txt")
```

```Output
True
OZO
```

These commands write the decoded string, the text `OZO` and a line break, to `decoded.txt`, and then show the file's contents. To remove the example folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse`.

### Example 2: Copy a file by way of Base64

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Force
Get-OZOFileToBase64 -Path "C:\Windows\win.ini" | Set-OZOBase64ToFile -Path (Join-Path -Path $Folder.FullName -ChildPath "win-copy.ini")
```

```Output
True
```

These commands read `win.ini` as a Base64 string and pipe the string to the function, which writes a copy to the example folder. To remove the example folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse`.

### Example 3: See what would be written

```powershell
Set-OZOBase64ToFile -Base64 "T1pPDQo=" -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example\decoded.txt") -WhatIf
```

```Output
What if: Performing the operation "Write the decoded base-64 string" on target "C:\Users\Example\AppData\Local\Temp\OZOFiles-Docs-Example\decoded.txt".
```

This command shows the file that would be written, and writes nothing. It returns no True or False.

### Example 4: Write to a folder that doesn't exist

```powershell
Set-OZOBase64ToFile -Base64 "T1pPDQo=" -Path "C:\NoSuchFolder\decoded.txt"
```

```Output
False
```

This command returns False, because the folder doesn't exist. The function doesn't create folders.

### Example 5: Catch an invalid Base64 string

```powershell
$Folder = New-Item -ItemType Directory -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Force
try {
    Set-OZOBase64ToFile -Base64 "Not Base64!" -Path (Join-Path -Path $Folder.FullName -ChildPath "invalid.txt") -ErrorAction Stop
} catch {
    "The string isn't valid Base64."
}
```

```Output
The string isn't valid Base64.
```

These commands catch the error that an invalid Base64 string raises. Nothing is written. To remove the example folder afterwards, run `Remove-Item -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -Recurse`.

## Parameters

### -Base64

Specifies the Base64 string to decode. You can pipe a string to this parameter.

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

### -Confirm

Prompts you for confirmation before writing the file.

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

Specifies the path of the file to write, exactly as `Path` does. It's provided so that every OZOFiles function that takes a path accepts `LiteralPath`.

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

Specifies the path of the file to write. An existing file is replaced. Characters such as `[` and `]` are taken literally; this parameter has never read wildcard characters.

#### Parameter properties

| | |
|---|---|
| Type: | String |
| Default value: | None |
| Supports wildcards: | False |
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

### -WhatIf

Shows what would happen if the function runs. The function doesn't check the folder or write the file, and returns no output.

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

You can pipe a Base64 string to this function.

## Outputs

### System.Boolean

This function returns True if the file was written, and False if it refuses the path (see [Description](#description)), the folder doesn't exist or isn't writable, or the write fails. It returns no output with `WhatIf`, or when you decline `Confirm`.

## Notes

- To check that the folder is writable, the function creates a temporary file in it, which the system deletes as soon as it is closed; this updates the folder's last write time.
- The file is replaced without a prompt, unless you use `Confirm`.
- Don't run it in an elevated session against a folder that other users can write to: a link or junction that someone places there can redirect the write to another location.
- Version 1.4.0 changed three results, in both PowerShell 7 and Windows PowerShell 5.1. A path that names an alternate data stream now returns False and writes nothing; before, PowerShell 7 wrote the stream and returned True. A reserved device name such as `NUL` or `COM1` now returns False and writes nothing; before, the bytes could go to the device. A path that can't be resolved now returns False; before, the function raised an error. See the [change log](../CHANGELOG.md).

## Related Links

- [Get-OZOFileToBase64](Get-OZOFileToBase64.md)
- [Test-OZOPath](Test-OZOPath.md)
- [OZOFiles module](../README.md)
