# Copyright (C) 2025-2026 Andy Lievertz
# This module is free software, released under the GNU General Public License,
# version 2 only (GPL-2.0-only). It comes with no warranty, to the extent permitted
# by law; see sections 11 and 12 of the licence:
# https://www.gnu.org/licenses/old-licenses/gpl-2.0.html
# SPDX-License-Identifier: GPL-2.0-only

# Use strict mode for the whole module
Set-StrictMode -Version Latest

# CLASSES

# OZODirectorySummary class
Class OZODirectorySummary {
    # PROPERTIES: Booleans, DateTimes, Int32s, Int64s and Strings
    [Boolean]  $Validates            = $true
    [DateTime] $newestChildWriteTime = (Get-Date -Year 1970 -Month 01 -Day 01 -Hour 00 -Minute 00 -Second 00)
    [Int32]    $longLength           = 0
    [Int64]    $totalSizeBytes       = 0
    [String]   $Path                 = $null
    # PROPERTIES: FileSystemInfo Lists
    [System.Collections.Generic.List[System.IO.FileSystemInfo]] $longPaths    = @()
    [System.Collections.Generic.List[System.IO.FileSystemInfo]] $problemPaths = @()
    # PROPERTIES: String Lists
    [System.Collections.Generic.List[String]] $objectSIDs = @()
    # METHODS: Constructor method
    OZODirectorySummary($LongLength,$Path) {
        # Set properties
        $this.longLength = $longLength
        $this.Path       = $Path
        # Determine if the path exists and is readable
        If ($this.ValidateEnvironment() -eq $true) {
            # Path exists and is readable; get the directory summary
            $this.GetDirectorySummary()
        } Else {
            # Path does not exist or is not readable; set Validates to False
            $this.Validates = $false
        }
    }
    # METHODS: ValidateEnvironment method
    Hidden [Boolean] ValidateEnvironment() {
        # Control variable
        [Boolean] $Return = $true
        # Determine if the path exists and is readable; an empty folder is readable, and the check writes nothing
        If ((Test-OZOFilesReadable -Path $this.Path) -eq $true) {
            # Path exists and is readable; store its full path
            $this.Path = (Get-Item -Path $this.Path).FullName
        } Else {
            # Path does not exist or is not readable; log an error and set return
            Write-OZOProvider -Message ($this.Path + " does not exist or is not readable.") -Level "Error"
            $Return = $false
        }
        # Return
        return $Return
    }
    # METHODS: GetDirectorySummary method
    Hidden [Void] GetDirectorySummary() {
        # Start newestChildWriteTime at the last write time of the path itself
        $this.newestChildWriteTime = (Get-Item -LiteralPath $this.Path).LastWriteTime
        # Iterate over the SIDs in the access rules of the path, including inherited rules; read as SIDs, since translating fails for identities such as ALL APPLICATION PACKAGES
        ForEach ($identityReference in @((Get-Item -LiteralPath $this.Path | Get-Acl).GetAccessRules($true,$true,[System.Security.Principal.SecurityIdentifier]) | ForEach-Object { $_.IdentityReference })) {
            # Get the SID string
            [String] $sid = $identityReference.Value
            # Determine if objectSIDs lacks this SID; if so, add it
            If ($this.objectSIDs -NotContains $sid) { $this.objectSIDs.Add($sid) }
        }
        # Iterate over the children of the path, recursively
        ForEach ($childItem in (Get-ChildItem -LiteralPath $this.Path -Recurse)) {
            # Try to get the item
            Try {
                $null = Get-Item -LiteralPath $childItem.FullName -ErrorAction Stop
                # Success; iterate over the SIDs in this item's explicit access rules, read as SIDs so no translation can fail
                ForEach ($identityReference in @(($childItem | Get-Acl).GetAccessRules($true,$false,[System.Security.Principal.SecurityIdentifier]) | ForEach-Object { $_.IdentityReference })) {
                    # Get the SID string
                    [String] $sid = $identityReference.Value
                    # Determine if objectSIDs lacks this SID; if so, add it
                    If ($this.objectSIDs -NotContains $sid) { $this.objectSIDs.Add($sid) }
                }
                # Determine if this item was written after newestChildWriteTime; if so, update it
                If ($childItem.LastWriteTime -gt $this.newestChildWriteTime) { $this.newestChildWriteTime = $childItem.LastWriteTime }
                # Determine if this item is a file; if so, add its length to totalSizeBytes (a folder has no length of its own)
                If ($childItem -is [System.IO.FileInfo]) { $this.totalSizeBytes = $this.totalSizeBytes + $childItem.Length }
                # Determine if the full path of this item has at least longLength characters
                If ($childItem.FullName.Length -ge $this.longLength) {
                    # Path is long; add the item to longPaths
                    $this.longPaths.Add($childItem)
                }
            } Catch {
                # Failure; record the error on the item and add it to problemPaths
                Add-Member -InputObject $childItem -MemberType NoteProperty -Name "ErrorMessage" -Value $_
                $this.problemPaths.Add($childItem)
            }
        }
    }
}

# PRIVATE FUNCTIONS

# Test-OZOFilesReadable function
Function Test-OZOFilesReadable {
    <#
        .SYNOPSIS
        Determines whether a path exists and can be read.
        .DESCRIPTION
        The Test-OZOFilesReadable function returns True if a path exists and can be read, and otherwise False. A folder is readable when its contents can be listed, even if it's empty; a file is readable when it can be opened for reading. The check writes nothing. Path is resolved as Get-Item -Path resolves it, so a path that matches more than one item returns False. The function isn't exported.
        .PARAMETER Path
        Specifies the path to test.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.Boolean. This function returns True if the path is readable, and otherwise False.
    #>

    # Parameters
    [CmdletBinding()]
    [OutputType([Boolean])]
    Param(
        [Parameter(Mandatory=$true)][String]$Path
    )
    # Try to get the item and read it
    Try {
        $Item = Get-Item -Path $Path -ErrorAction Stop
        # Determine if the item is a folder
        If ($Item -is [System.IO.DirectoryInfo]) {
            # Item is a folder; list its contents and return True
            $null = Get-ChildItem -LiteralPath $Item.FullName -ErrorAction Stop
            return $true
        # ElseIf determine if the item is a file
        } ElseIf ($Item -is [System.IO.FileInfo]) {
            # Item is a file; open it for reading, letting other programs keep it open, and return True
            $fileStream = [System.IO.File]::Open($Item.FullName,[System.IO.FileMode]::Open,[System.IO.FileAccess]::Read,[System.IO.FileShare]::ReadWrite)
            $fileStream.Dispose()
            return $true
        }
    } Catch {
        # Failure; path does not exist or can't be read
        Write-Verbose -Message ($Path + " does not exist or can't be read: " + $_.Exception.Message)
    }
    # Return False; the path is not a single readable file or folder
    return $false
}

# New-OZOFilesProbeFile function
Function New-OZOFilesProbeFile {
    <#
        .SYNOPSIS
        Creates a temporary file that the system deletes as soon as it is closed.
        .DESCRIPTION
        The New-OZOFilesProbeFile function tests whether a file can be created at LiteralPath: it creates the file with FileMode CreateNew (so an existing file is never opened or changed) and FileOptions DeleteOnClose, and closes it at once, so nothing is left behind, even in a folder where files can be created but not deleted. LiteralPath must be a full file-system path; it is used as it is, so brackets aren't wildcards. With WhatIf, or when the caller declines Confirm, nothing is created and the function returns False. If the file can't be created, the function raises the error as a terminating error for the calling statement. Test-OZOPath uses it; it is a wrapper around a static .NET call so that the unit tests can guard it. The function isn't exported.
        .PARAMETER LiteralPath
        Specifies the full path of the temporary file. The file must not exist.
        .PARAMETER WhatIf
        Shows what would happen if the function runs. The function creates nothing and returns False.
        .PARAMETER Confirm
        Prompts you for confirmation before creating the file.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.Boolean. This function returns True when the file was created and deleted, and False with WhatIf or when you decline Confirm.
    #>

    # Parameters
    [CmdletBinding(SupportsShouldProcess = $true)]
    [OutputType([Boolean])]
    Param(
        [Parameter(Mandatory=$true)][String]$LiteralPath
    )
    # Determine if ShouldProcess confirms creating the file; it doesn't with -WhatIf from Test-OZOPath, or when the caller declines -Confirm
    If ($PSCmdlet.ShouldProcess($LiteralPath,"Create and delete a temporary file")) {
        # ShouldProcess confirms; try to create the file and close it, which deletes it
        Try {
            $probeStream = [System.IO.FileStream]::new($LiteralPath,[System.IO.FileMode]::CreateNew,[System.IO.FileAccess]::Write,[System.IO.FileShare]::None,1,[System.IO.FileOptions]::DeleteOnClose)
            $probeStream.Dispose()
            # Success; return True
            return $true
        } Catch {
            # Failure; raise the error in the caller's statement
            $PSCmdlet.ThrowTerminatingError($_)
        }
    }
    # ShouldProcess declined; return False
    return $false
}

# Write-OZOFilesByteArray function
Function Write-OZOFilesByteArray {
    <#
        .SYNOPSIS
        Writes bytes to a file, replacing any existing file.
        .DESCRIPTION
        The Write-OZOFilesByteArray function is a small wrapper around [System.IO.File]::WriteAllBytes, so that the unit tests can replace the write (a static .NET call can't be mocked). Path must be a full file-system path. If the write fails, the function raises the error as a terminating error for the calling statement, so the caller's statement ends and returns nothing. The function isn't exported.
        .PARAMETER Path
        Specifies the full path of the file to write.
        .PARAMETER Bytes
        Specifies the bytes to write.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.Boolean. This function returns True when the bytes were written.
    #>

    # Parameters
    [CmdletBinding()]
    [OutputType([Boolean])]
    Param(
        [Parameter(Mandatory=$true)][String]$Path,
        [Parameter(Mandatory=$true)][AllowEmptyCollection()][Byte[]]$Bytes
    )
    # Try to write the bytes
    Try {
        [System.IO.File]::WriteAllBytes($Path,$Bytes)
        # Success; return True
        return $true
    } Catch {
        # Failure; raise the error in the caller's statement, so the caller doesn't carry on as if the write had succeeded
        $PSCmdlet.ThrowTerminatingError($_)
    }
}

# FUNCTIONS

# Get-OZOChildWriteTime function
Function Get-OZOChildWriteTime {
    <#
        .SYNOPSIS
        Gets the newest or oldest write time of the items in a folder.
        .DESCRIPTION
        The Get-OZOChildWriteTime function returns the newest last write time of the files and subfolders in a folder, searching all its subfolders, or the oldest when you use the Oldest parameter. The folder's own write time isn't included, and hidden items are skipped. If the path doesn't exist, can't be read, or has no items that aren't hidden, the function returns 1970-01-01 00:00:00, with or without Oldest.
        .PARAMETER Oldest
        Returns the oldest write time instead of the newest.
        .PARAMETER Path
        Specifies the folder to inspect. The default is the current location.
        .PARAMETER WhatIf
        Shows what would happen if the function runs. The function changes nothing, so this parameter has no effect; it's kept so that scripts written for earlier versions keep working.
        .PARAMETER Confirm
        Prompts you for confirmation before running the function. The function changes nothing and never prompts, so this parameter has no effect; it's kept so that scripts written for earlier versions keep working.
        .EXAMPLE
        Get-OZOChildWriteTime -Path $PSHOME
        This command gets the newest write time of the files and folders in the PowerShell installation folder.
        .EXAMPLE
        Get-OZOChildWriteTime -Path $PSHOME -Oldest
        This command gets the oldest write time of the files and folders in the PowerShell installation folder.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.DateTime. This function returns the newest or oldest write time, or 1970-01-01 00:00:00 if the path can't be read or has no items.
        .LINK
        https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/blob/main/Documentation/Get-OZOChildWriteTime.md
        .NOTES
        Folders under Path that can't be read are written to the error stream and skipped. Characters such as [ and ] in Path are treated as wildcard characters.
    #>

    # Parameters
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSShouldProcess', '', Justification = 'Read-only function; SupportsShouldProcess is kept only so that callers passing -WhatIf or -Confirm, which version 1.1.0 accepted, keep working.')]
    [CmdLetBinding(SupportsShouldProcess = $true)]
    [OutputType([DateTime])]
    Param(
        [Parameter(Mandatory=$false,HelpMessage="Returns the oldest write time instead of the newest.")][Switch]$Oldest,
        [Parameter(Mandatory=$false,HelpMessage="Specifies the folder to inspect. The default is the current location.")][String]$Path = (Get-Location)
    )
    # Set starting values: 1970-01-01 for the newest write time, and now for the oldest
    [DateTime] $newestChildWriteTime = (Get-Date -Year 1970 -Month 01 -Day 01 -Hour 00 -Minute 00 -Second 00)
    [DateTime] $oldestChildWriteTime = (Get-Date)
    # Determine if the path exists and is readable
    If ((Test-OZOPath -Path $Path) -eq $true) {
        # Path exists and is readable; iterate over its children, recursively
        ForEach ($childItem in (Get-ChildItem -Recurse -Path $Path)) {
            # Determine if the write time is newer than the current newestChildWriteTime
            If ($childItem.LastWriteTime -gt $newestChildWriteTime) {
                # Write time is newer; update newestChildWriteTime
                $newestChildWriteTime = $childItem.LastWriteTime
            }
            # Determine if the write time is older than the current oldestChildWriteTime
            If ($childItem.LastWriteTime -lt $oldestChildWriteTime) {
                # Write time is older; update oldestChildWriteTime
                $oldestChildWriteTime = $childItem.LastWriteTime
            }
        }
        # Determine if Oldest was specified
        If ($Oldest -eq $true) {
            # Oldest was specified; return oldestChildWriteTime
            return $oldestChildWriteTime
        } Else {
            # Oldest was not specified; return newestChildWriteTime
            return $newestChildWriteTime
        }
    } Else {
        # Path does not exist or is not readable; return 1970-01-01 00:00:00
        return $newestChildWriteTime
    }
}

# Get-OZODirectorySummary function
Function Get-OZODirectorySummary {
    <#
        .SYNOPSIS
        Gets a summary of a folder and everything under it.
        .DESCRIPTION
        The Get-OZODirectorySummary function returns an OZODirectorySummary object that summarises a folder and everything under it: the total size of its files in bytes, the newest last write time, the items whose full path has at least LongLength characters, the items that couldn't be read, and the security identifiers (SIDs) in the access rules of the folder and in the explicit (not inherited) access rules of the items under it. Hidden items are skipped. Check the object's Validates property first: if it is False, the path doesn't exist or can't be read, an Error event naming the path was written to the event log, and the other properties keep their default values.
        .PARAMETER LongLength
        Specifies the number of characters from which a full path counts as long. The default is 256.
        .PARAMETER Path
        Specifies the folder to summarise.
        .EXAMPLE
        Get-OZODirectorySummary -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example")
        This command summarises the OZOFiles-Docs-Example folder in the temporary folder, and everything under it.
        .EXAMPLE
        (Get-OZODirectorySummary -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -LongLength 80).longPaths | Select-Object -ExpandProperty FullName
        This command lists the items under the OZOFiles-Docs-Example folder whose full path has 80 characters or more.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        OZODirectorySummary. This function returns an OZODirectorySummary object.
        .LINK
        https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/blob/main/Documentation/Get-OZODirectorySummary.md
        .NOTES
        When the path doesn't exist or can't be read, an Error event that contains the path is written through OZOLogger: to the One Zero One provider when it is available, and otherwise to the Microsoft-Windows-PowerShell provider with event ID 4100. Folders under Path that can't be listed are written to the error stream and skipped. Characters such as [ and ] in Path are treated as wildcard characters.
    #>

    # Parameters
    [CmdLetBinding()] Param (
        [Parameter(Mandatory=$false,HelpMessage="Specifies the number of characters from which a full path counts as long. The default is 256.")][Int32]$LongLength = 256,
        [Parameter(Mandatory=$true,HelpMessage="Specifies the folder to summarise.")][String]$Path
    )
    # Create an OZODirectorySummary object and return it
    return [OZODirectorySummary]::new($LongLength,$Path)
}

# Get-OZOFileIsLocked function
Function Get-OZOFileIsLocked {
    <#
        .SYNOPSIS
        Determines whether a file is locked, so that it can't be opened for writing.
        .DESCRIPTION
        The Get-OZOFileIsLocked function tries to open each file for writing, closes it straight away, and returns True if the file can't be opened, which usually means that another process has it open. It returns False when the file opens, for a folder, and for a path that doesn't exist or whose item can't be read. A read-only file, or a file that you don't have permission to write, also returns True. The function returns one Boolean for each path, in order, whether the paths come from the Path parameter or the pipeline.
        .PARAMETER Path
        Specifies the paths of the files to check. You can pipe strings, or file objects such as the output of Get-ChildItem, to this parameter.
        .EXAMPLE
        Get-OZOFileIsLocked -Path (Join-Path -Path $env:TEMP -ChildPath "example.txt")
        This command returns True if example.txt in the temporary folder can't be opened for writing, for example because another process has it open, and otherwise False.
        .EXAMPLE
        Get-ChildItem -Path $env:TEMP -File | Get-OZOFileIsLocked
        This command returns one Boolean for each file in the temporary folder, in the order that Get-ChildItem lists them.
        .INPUTS
        System.String[]. You can pipe paths to this function.
        .INPUTS
        System.IO.FileInfo. You can pipe objects that have a FullName or PSPath property, such as the output of Get-ChildItem, to this function.
        .OUTPUTS
        System.Boolean. This function returns True for each file that can't be opened for writing, and otherwise False.
        .LINK
        https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/blob/main/Documentation/Get-OZOFileIsLocked.md
        .NOTES
        Characters such as [ and ] in Path are treated as wildcard characters.
    #>

    # Parameters
    [CmdletBinding()]
    [OutputType([Boolean])]
    Param(
        [Parameter(Mandatory=$true,ValueFromPipeline=$true,ValueFromPipelineByPropertyName=$true,HelpMessage="Specifies the paths of the files to check. You can pipe strings, or file objects such as the output of Get-ChildItem, to this parameter.")][Alias("FullName","PSPath")][String[]]$Path
    )
    # Process each path from the parameter or the pipeline
    Process {
        # Iterate over the paths; return one result for each
        ForEach ($pathElement in $Path) {
            # Try to get the item
            Try {
                $Item = (Get-Item -Path $pathElement -ErrorAction Stop)
                # Success; determine if the item is a file
                If ($Item.PSIsContainer -eq $false) {
                    # Item is a file; try to open it for writing
                    Try {
                        $fileStream = [System.IO.File]::Open($Item.FullName,"Open","Write")
                        $fileStream.Close()
                        $fileStream.Dispose()
                        # Success; the file is not locked
                        $false
                    } Catch {
                        # Failure; the file is locked or can't be opened for writing
                        $true
                    }
                } Else {
                    # Item is a folder; a folder is never locked
                    $false
                }
            } Catch {
                # Failure; the path does not exist or can't be read
                $false
            }
        }
    }
}

# Get-OZOFileToBase64 function
Function Get-OZOFileToBase64 {
    <#
        .SYNOPSIS
        Converts the contents of a file to a Base64 string.
        .DESCRIPTION
        The Get-OZOFileToBase64 function reads a file and returns its contents as a Base64 string. If the path doesn't exist, is a folder, matches more than one item, or names a file that can't be read, the function returns the string "File not found" instead, which isn't valid Base64. An empty file returns an empty string. The function returns one string for each path piped to it.
        .PARAMETER Path
        Specifies the path of the file to convert. You can pipe a path to this parameter.
        .PARAMETER WhatIf
        Shows what would happen if the function runs. The function changes nothing, so this parameter has no effect; it's kept so that scripts written for earlier versions keep working.
        .PARAMETER Confirm
        Prompts you for confirmation before running the function. The function changes nothing and never prompts, so this parameter has no effect; it's kept so that scripts written for earlier versions keep working.
        .EXAMPLE
        Get-OZOFileToBase64 -Path "C:\Windows\win.ini"
        This command returns the contents of win.ini as a Base64 string.
        .EXAMPLE
        "C:\Windows\win.ini", "C:\NoSuchFile.txt" | Get-OZOFileToBase64
        This command returns a Base64 string for win.ini, and then "File not found" for the file that doesn't exist.
        .INPUTS
        System.String. You can pipe a path to this function.
        .OUTPUTS
        System.String. This function returns the Base64 string, or "File not found".
        .LINK
        https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/blob/main/Documentation/Get-OZOFileToBase64.md
        .NOTES
        The whole file is read into memory. Characters such as [ and ] in Path are treated as wildcard characters.
    #>

    # Parameters
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSShouldProcess', '', Justification = 'Read-only function; SupportsShouldProcess is kept only so that callers passing -WhatIf or -Confirm, which version 1.1.0 accepted, keep working.')]
    [CmdLetBinding(SupportsShouldProcess = $true)]
    [OutputType([String])]
    Param(
        [Parameter(Mandatory=$true,HelpMessage="Specifies the path of the file to convert. You can pipe a path to this parameter.",ValueFromPipeline=$true)][String]$Path
    )
    # Process each path from the parameter or the pipeline
    Process {
        # Control variable; "File not found" unless the file is read
        [String] $Result = "File not found"
        # Try to get the item and read it
        Try {
            $Item = Get-Item -Path $Path -ErrorAction Stop
            # Determine if the item is a single file
            If ($Item -is [System.IO.FileInfo]) {
                # Item is a file; convert it to Base64, reading it by its file-system path because .NET doesn't know PowerShell drives or locations
                $Result = [System.Convert]::ToBase64String([System.IO.File]::ReadAllBytes($Item.FullName))
            }
            # Success
        } Catch {
            # Failure; path does not exist or can't be read
            Write-Verbose -Message ($Path + " does not exist or can't be read: " + $_.Exception.Message)
        }
        # Return the Base64 string or "File not found"
        return $Result
    }
}

# Set-OZOBase64ToFile function
Function Set-OZOBase64ToFile {
    <#
        .SYNOPSIS
        Decodes a Base64 string and writes the bytes to a file.
        .DESCRIPTION
        The Set-OZOBase64ToFile function decodes a Base64 string and writes the bytes to a file, replacing the file if it exists. A relative path or a bare file name is resolved against the current PowerShell location, and PowerShell drive paths are accepted. The folder must already exist. The function returns True if the file was written, and False if the folder doesn't exist or isn't writable, or if the write fails (for example, when another process has the file locked, or Path names a folder); a failed write also writes an error. With WhatIf, or when you decline Confirm, it neither checks the folder nor writes, and returns no output. If Base64 isn't a valid Base64 string, nothing is written and a MethodInvocationException error (wrapping a FormatException) is raised: inside a try block, or with -ErrorAction Stop, it stops the function and can be caught; otherwise, the function writes the error and returns False. Any file already at Path is left unchanged.
        .PARAMETER Base64
        Specifies the Base64 string to decode. You can pipe a string to this parameter.
        .PARAMETER Path
        Specifies the path of the file to write. An existing file is replaced.
        .PARAMETER WhatIf
        Shows what would happen if the function runs. The function doesn't check the folder or write the file, and returns no output.
        .PARAMETER Confirm
        Prompts you for confirmation before writing the file.
        .EXAMPLE
        Set-OZOBase64ToFile -Base64 "T1pPDQo=" -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Example.txt")
        This command writes the text OZO, followed by a line break, to OZOFiles-Example.txt in the temporary folder, and returns True.
        .EXAMPLE
        Get-OZOFileToBase64 -Path "C:\Windows\win.ini" | Set-OZOBase64ToFile -Path (Join-Path -Path $env:TEMP -ChildPath "win-copy.ini")
        This command copies win.ini to the temporary folder by way of a Base64 string, and returns True.
        .INPUTS
        System.String. You can pipe a Base64 string to this function.
        .OUTPUTS
        System.Boolean. This function returns True if the file was written, and False if the folder doesn't exist or isn't writable, or if the write fails. It returns no output with WhatIf, or when you decline Confirm.
        .LINK
        https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/blob/main/Documentation/Set-OZOBase64ToFile.md
        .NOTES
        To check that the folder is writable, the function creates a temporary file in it, which the system deletes as soon as it is closed; this updates the folder's last write time. Paths outside the file system (such as HKCU:\ or Variable:\), paths that aren't rooted, \?\ and \.\ device paths, and paths with no folder return False and write nothing. For an alternate data stream (file.txt:stream), PowerShell 7 writes the stream and returns True, while Windows PowerShell 5.1 writes a NotSupportedException error and returns False. Don't run this function elevated against a folder that other users can write to: a link or junction placed there can redirect the write.
    #>

    # Parameters
    [CmdLetBinding(SupportsShouldProcess = $true)]
    [OutputType([Boolean])]
    Param(
        [Parameter(Mandatory=$true,HelpMessage="Specifies the Base64 string to decode. You can pipe a string to this parameter.",ValueFromPipeline=$true)][String]$Base64,
        [Parameter(Mandatory=$true,HelpMessage="Specifies the path of the file to write. An existing file is replaced.")][String]$Path
    )
    # Process each string from the parameter or the pipeline
    Process {
        # Resolve Path against the PowerShell location, not the process's working directory, and get the provider it belongs to
        $fileProvider = $null
        $fileDrive    = $null
        [String] $fullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path,[ref]$fileProvider,[ref]$fileDrive)
        # Determine if ShouldProcess confirms writing the file; it doesn't with -WhatIf, or when the caller declines -Confirm
        If ($PSCmdlet.ShouldProcess($fullPath,"Write the decoded base-64 string")) {
            # ShouldProcess confirms; get the folder of a file-system path that is rooted and isn't a \\?\ or \\.\ device path
            [String] $Directory = $null
            # Determine if Path is an ordinary file-system path
            If ($null -ne $fileProvider -and $fileProvider.Name -eq "FileSystem" -and $fullPath -notmatch '^\\\\[?.]\\' -and [System.IO.Path]::IsPathRooted($fullPath) -eq $true) {
                # Path is an ordinary file-system path; get its folder
                $Directory = [System.IO.Path]::GetDirectoryName($fullPath)
            }
            # Determine if there is no such folder (another provider such as the registry, a device path, or a root folder)
            If ([String]::IsNullOrEmpty($Directory) -eq $true) {
                # Path has no such folder; write nothing and return False
                Write-Verbose -Message ($Path + " is not a file path that this function writes to.")
                return $false
            }
            # Determine if the folder exists and is writable; escape it so it's literal, and never pass on -WhatIf or -Confirm
            If ((Test-OZOPath -Path ([System.Management.Automation.WildcardPattern]::Escape($Directory)) -Writable -WhatIf:$false -Confirm:$false) -eq $true) {
                # Folder is writable; decode and write the file, leaving writtenFile False if either fails
                [Boolean] $writtenFile = $false
                $writtenFile = (Write-OZOFilesByteArray -Path $fullPath -Bytes ([Convert]::FromBase64String($Base64)))
                # Determine if the write succeeded and the file exists
                If ($writtenFile -eq $true -and (Test-Path -LiteralPath $fullPath -PathType Leaf) -eq $true) {
                    # File was written; return True
                    return $true
                } Else {
                    # Write failed or the file does not exist; return False
                    return $false
                }
            } Else {
                # Folder does not exist or is not writable; return False
                return $false
            }
        }
    }
}

# Test-OZOPath function
Function Test-OZOPath {
    <#
        .SYNOPSIS
        Determines whether a path exists and is readable, or is writable.
        .DESCRIPTION
        The Test-OZOPath function returns True if a path exists and is readable, and otherwise False. With the Writable parameter, it returns True if the path is writable instead. For a folder, readable means that it holds at least one item that isn't hidden, so an empty folder returns False; writable means that a temporary file could be created in it, which the system deletes as soon as it is closed. For a file, the results don't match real access: a file that isn't read-only is readable but not writable, and a read-only file is writable but not readable. These results are kept so that existing scripts keep working; see Known issues in the documentation. The function returns one Boolean for each path piped to it.
        .PARAMETER Path
        Specifies the path to test. You can pipe a path to this parameter.
        .PARAMETER Writable
        Tests whether the path is writable, instead of whether it is readable.
        .PARAMETER WhatIf
        Shows what would happen if the function runs. With Writable, the function creates no temporary file and returns False.
        .PARAMETER Confirm
        Prompts you for confirmation before running the function. With Writable, it asks once before creating its temporary file, which the system deletes as soon as it is closed.
        .EXAMPLE
        Test-OZOPath -Path $env:TEMP -Writable
        This command returns True if a file can be created in the temporary folder.
        .EXAMPLE
        Test-OZOPath -Path "C:\NoSuchFolder"
        This command returns False, because the folder doesn't exist.
        .INPUTS
        System.String. You can pipe a path to this function.
        .OUTPUTS
        System.Boolean. This function returns True if the path is readable (or, with Writable, writable), and otherwise False.
        .LINK
        https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/blob/main/Documentation/Test-OZOPath.md
        .NOTES
        Testing a folder with Writable creates a temporary file in it, which the system deletes as soon as it is closed; this updates the folder's last write time. Don't run it elevated against a folder that other users can write to: a link or junction placed there can redirect the file. Characters such as [ and ] in Path are treated as wildcard characters.
    #>

    # Parameters
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSShouldProcess', '', Justification = 'SupportsShouldProcess is kept so that callers passing -WhatIf or -Confirm, which version 1.1.0 accepted, keep working; the writability probe honours them through New-Item.')]
    [CmdLetBinding(SupportsShouldProcess = $true)]
    [OutputType([Boolean])]
    Param(
        [Parameter(Mandatory=$true,HelpMessage="Specifies the path to test. You can pipe a path to this parameter.",ValueFromPipeline=$true)][String]$Path,
        [Parameter(Mandatory=$false,HelpMessage="Tests whether the path is writable, instead of whether it is readable.")][Switch]$Writable
    )
    # Process each path from the parameter or the pipeline
    Process {
        # Control variables for readable and writable
        [Boolean] $isReadable = $false
        [Boolean] $isWritable = $false
        # Declare the item that holds the properties of the path
        [System.IO.FileSystemInfo] $Item = $null
        # Try to get the item
        Try {
            $Item = Get-Item -Path $Path -ErrorAction Stop
            # Success; determine if the path is a file
            If ((Test-Path -Path $Path -PathType Leaf -ErrorAction SilentlyContinue) -eq $true) {
                # Path is a file; readable means not read-only, and writable means read-only (inverted; kept for compatibility)
                $isReadable = -Not $Item.IsReadOnly
                $isWritable = $Item.IsReadOnly
            } Else {
                # Path is a folder; set readable if it lists at least one item that is not hidden
                $isReadable = [Boolean](Get-ChildItem -Path $Path -ErrorAction SilentlyContinue)
                # Determine if Writable was specified; only then write a probe file
                If ($Writable -eq $true) {
                    # Writable was specified; use the folder Get-Item resolved, so the path is never resolved twice and brackets stay literal
                    [String] $probeFolder = $null
                    # Determine if Get-Item found the folder
                    If ($null -ne $Item) {
                        # Folder was found; use its full path
                        $probeFolder = $Item.FullName
                    } Else {
                        # Folder was not found (Path has brackets, such as "Lab [1]"); resolve Path literally, as 1.1.0 did
                        $probeFolder = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)
                    }
                    # Build a probe file path with a random name
                    [String] $TestPath = [System.IO.Path]::Combine($probeFolder,(New-Guid).Guid)
                    # Try to create the probe file; the system deletes it when it is closed
                    Try {
                        $isWritable = (New-OZOFilesProbeFile -LiteralPath $TestPath -ErrorAction Stop)
                        # Success
                    } Catch {
                        # Failure; set writable to False
                        $isWritable = $false
                    }
                }
            }
        } Catch {
            # Failure; path does not exist or is not accessible, so set readable and writable to False
            $isReadable = $false
            $isWritable = $false
        }
        # Determine if Writable was specified
        If ($Writable -eq $true) {
            # Writable was specified; return writable
            return $isWritable
        } Else {
            # Writable was not specified; return readable
            return $isReadable
        }
    }
}

# Export the public functions
Export-ModuleMember -Function Get-OZOChildWriteTime,Get-OZODirectorySummary,Get-OZOFileIsLocked,Get-OZOFileToBase64,Set-OZOBase64ToFile,Test-OZOPath
