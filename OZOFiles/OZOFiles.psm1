# Copyright (C) 2025-2026 Andy Lievertz
# This module is free software, released under the GNU General Public License,
# version 3 only (GPL-3.0-only). It comes with no warranty, to the extent permitted
# by law; see sections 15 and 16 of the licence:
# https://www.gnu.org/licenses/gpl-3.0.html
# SPDX-License-Identifier: GPL-3.0-only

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
    # METHODS: Constructor method; Path is read as Get-Item -Path reads it, and hidden items are skipped
    OZODirectorySummary($LongLength,$Path) {
        # Summarise the path
        $this.Initialize($LongLength,$Path,$false,$false)
    }
    # METHODS: Constructor method; with LiteralPath, Path is taken literally, and with Force, hidden and system items are included, and Path may itself be hidden
    OZODirectorySummary($LongLength,$Path,[Boolean]$LiteralPath,[Boolean]$Force) {
        # Summarise the path
        $this.Initialize($LongLength,$Path,$LiteralPath,$Force)
    }
    # METHODS: Initialize method
    Hidden [Void] Initialize($LongLength,$Path,[Boolean]$LiteralPath,[Boolean]$Force) {
        # Set properties
        $this.longLength = $LongLength
        $this.Path       = $Path
        # Determine if the path exists and is readable; with Force, a hidden path counts as found
        If ($this.ValidateEnvironment($LiteralPath,$Force) -eq $true) {
            # Path exists and is readable; get the directory summary
            $this.GetDirectorySummary($Force)
        } Else {
            # Path does not exist or is not readable; set Validates to False
            $this.Validates = $false
        }
    }
    # METHODS: ValidateEnvironment method, reading Path as Get-Item -Path reads it
    Hidden [Boolean] ValidateEnvironment() {
        # Validate with Path read as a wildcard pattern
        return $this.ValidateEnvironment($false)
    }
    # METHODS: ValidateEnvironment method, skipping a hidden path
    Hidden [Boolean] ValidateEnvironment([Boolean]$LiteralPath) {
        # Validate without Force, so a hidden path isn't found
        return $this.ValidateEnvironment($LiteralPath,$false)
    }
    # METHODS: ValidateEnvironment method; with Force, a hidden path is found, as Get-Item -Force finds it
    Hidden [Boolean] ValidateEnvironment([Boolean]$LiteralPath,[Boolean]$Force) {
        # Control variable
        [Boolean] $Return = $true
        # Determine if LiteralPath was specified
        If ($LiteralPath -eq $true) {
            # LiteralPath was specified; determine if the path exists and is readable, taking it literally
            If ((Test-OZOFilesReadable -LiteralPath $this.Path -Force:$Force) -eq $true) {
                # Path exists and is readable; store its full path
                $this.Path = (Get-Item -LiteralPath $this.Path -Force:$Force).FullName
            } Else {
                # Path does not exist or is not readable; log an error and set return
                Write-OZOProvider -Message ($this.Path + " does not exist or is not readable.") -Level "Error"
                $Return = $false
            }
        # ElseIf determine if the path exists and is readable; an empty folder is readable, and the check writes nothing
        } ElseIf ((Test-OZOFilesReadable -Path $this.Path -Force:$Force) -eq $true) {
            # Path exists and is readable; store its full path
            $this.Path = (Get-Item -Path $this.Path -Force:$Force).FullName
        } Else {
            # Path does not exist or is not readable; log an error and set return
            Write-OZOProvider -Message ($this.Path + " does not exist or is not readable.") -Level "Error"
            $Return = $false
        }
        # Return
        return $Return
    }
    # METHODS: GetDirectorySummary method, skipping hidden items
    Hidden [Void] GetDirectorySummary() {
        # Summarise without hidden items
        $this.GetDirectorySummary($false)
    }
    # METHODS: GetDirectorySummary method
    Hidden [Void] GetDirectorySummary([Boolean]$Force) {
        # Start newestChildWriteTime at the last write time of the path itself
        $this.newestChildWriteTime = (Get-Item -LiteralPath $this.Path -Force:$Force).LastWriteTime
        # Iterate over the SIDs in the access rules of the path, including inherited rules; read as SIDs, since translating fails for identities such as ALL APPLICATION PACKAGES
        ForEach ($identityReference in @((Get-Item -LiteralPath $this.Path -Force:$Force | Get-Acl).GetAccessRules($true,$true,[System.Security.Principal.SecurityIdentifier]) | ForEach-Object { $_.IdentityReference })) {
            # Get the SID string
            [String] $sid = $identityReference.Value
            # Determine if objectSIDs lacks this SID; if so, add it
            If ($this.objectSIDs -NotContains $sid) { $this.objectSIDs.Add($sid) }
        }
        # Iterate over the children of the path, recursively, including hidden and system items with Force (links are listed but never entered)
        ForEach ($childItem in (Get-ChildItem -LiteralPath $this.Path -Recurse -Force:$Force)) {
            # Try to get the item; with Force, so that a hidden item isn't reported as a problem path
            Try {
                $null = Get-Item -LiteralPath $childItem.FullName -Force:$Force -ErrorAction Stop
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
        The Test-OZOFilesReadable function returns True if a path exists and can be read, and otherwise False. A folder is readable when its contents can be listed, even if it's empty; a file is readable when it can be opened for reading. The check writes nothing. Path is resolved as Get-Item -Path resolves it, so a path that matches more than one item returns False; LiteralPath is taken literally. A hidden path returns False unless Force is used. The function isn't exported.
        .PARAMETER Path
        Specifies the path to test. Characters such as [ and ] are wildcard characters.
        .PARAMETER LiteralPath
        Specifies the path to test. Characters such as [ and ] are taken literally.
        .PARAMETER Force
        Finds the path even if it is hidden, as Get-Item -Force does.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.Boolean. This function returns True if the path is readable, and otherwise False.
    #>

    # Parameters
    [CmdletBinding(DefaultParameterSetName="Path")]
    [OutputType([Boolean])]
    Param(
        [Parameter(Mandatory=$true,ParameterSetName="Path")][String]$Path,
        [Parameter(Mandatory=$true,ParameterSetName="LiteralPath")][String]$LiteralPath,
        [Parameter(Mandatory=$false)][Switch]$Force
    )
    # Determine if LiteralPath was specified; if so, use it in messages
    If ($PSCmdlet.ParameterSetName -eq "LiteralPath") { $Path = $LiteralPath }
    # Try to get the item and read it
    Try {
        # Determine if LiteralPath was specified
        If ($PSCmdlet.ParameterSetName -eq "LiteralPath") {
            # LiteralPath was specified; get the item, taking the path literally, and finding a hidden item with Force
            $Item = Get-Item -LiteralPath $LiteralPath -Force:$Force -ErrorAction Stop
        } Else {
            # Path was specified; get the item, reading wildcard characters, and finding a hidden item with Force
            $Item = Get-Item -Path $Path -Force:$Force -ErrorAction Stop
        }
        # Determine if the item is a folder
        If ($Item -is [System.IO.DirectoryInfo]) {
            # Item is a folder; list its contents and return True
            $null = Get-ChildItem -LiteralPath $Item.FullName -ErrorAction Stop
            return $true
        # ElseIf determine if the item is a file
        } ElseIf ($Item -is [System.IO.FileInfo]) {
            # Item is a file; return whether it opens for reading, letting other programs keep it open
            return (Test-OZOFilesFileOpen -LiteralPath $Item.FullName -Access Read -Share ReadWrite)
        }
    } Catch {
        # Failure; path does not exist or can't be read
        Write-Verbose -Message ($Path + " does not exist or can't be read: " + $_.Exception.Message)
    }
    # Return False; the path is not a single readable file or folder
    return $false
}

# Test-OZOFilesFileOpen function
Function Test-OZOFilesFileOpen {
    <#
        .SYNOPSIS
        Determines whether an existing file can be opened with the given access and sharing.
        .DESCRIPTION
        The Test-OZOFilesFileOpen function opens an existing file with FileMode Open (so it never creates or truncates a file), the access and sharing given, and closes it at once without reading or writing anything. It returns True if the file opened, and False if it didn't: the file doesn't exist, the account lacks the access, the file is read-only (for Write), or another program has it open in a way that the sharing doesn't allow. LiteralPath must be a full file-system path; it is used as it is. Test-OZOPath and Test-OZOFilesReadable use it. The function isn't exported.
        .PARAMETER LiteralPath
        Specifies the full path of the file to open.
        .PARAMETER Access
        Specifies the access to open the file with: Read or Write.
        .PARAMETER Share
        Specifies what other programs may do with the file while it is open: None, Read or ReadWrite.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.Boolean. This function returns True if the file opened, and otherwise False.
    #>

    # Parameters
    [CmdletBinding()]
    [OutputType([Boolean])]
    Param(
        [Parameter(Mandatory=$true)][String]$LiteralPath,
        [Parameter(Mandatory=$true)][ValidateSet("Read","Write")][String]$Access,
        [Parameter(Mandatory=$true)][ValidateSet("None","Read","ReadWrite")][String]$Share
    )
    # Try to open the file and close it straight away
    Try {
        $fileStream = [System.IO.File]::Open($LiteralPath,[System.IO.FileMode]::Open,[System.IO.FileAccess]$Access,[System.IO.FileShare]$Share)
        $fileStream.Dispose()
        # Success; return True
        return $true
    } Catch {
        # Failure; the file doesn't exist, can't be opened with this access, or is open elsewhere
        Write-Verbose -Message ($LiteralPath + " can't be opened for " + $Access + ": " + $_.Exception.Message)
        return $false
    }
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

# Test-OZOFilesWindows function
Function Test-OZOFilesWindows {
    <#
        .SYNOPSIS
        Determines whether the session runs on Windows.
        .DESCRIPTION
        The Test-OZOFilesWindows function returns True on Windows, and otherwise False. It reads the operating system platform, because the $IsWindows variable doesn't exist in Windows PowerShell 5.1. The functions that read or change Windows access control lists, alternate data streams or reparse points use it; it is a function so that the unit tests can replace it. The function isn't exported.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.Boolean. This function returns True on Windows, and otherwise False.
    #>

    # Parameters
    [CmdletBinding()]
    [OutputType([Boolean])]
    Param()
    # Return whether the platform is Windows
    return ([System.Environment]::OSVersion.Platform -eq [System.PlatformID]::Win32NT)
}

# Get-OZOFilesPlatformError function
Function Get-OZOFilesPlatformError {
    <#
        .SYNOPSIS
        Gets the error record that a Windows-only function raises on another operating system.
        .DESCRIPTION
        The Get-OZOFilesPlatformError function returns an error record that holds a PlatformNotSupportedException naming the function, for the function to raise with ThrowTerminatingError. The function isn't exported.
        .PARAMETER Name
        Specifies the name of the Windows-only function.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.Management.Automation.ErrorRecord. This function returns the error record.
    #>

    # Parameters
    [CmdletBinding()]
    [OutputType([System.Management.Automation.ErrorRecord])]
    Param(
        [Parameter(Mandatory=$true)][String]$Name
    )
    # Return an error record that names the function
    return [System.Management.Automation.ErrorRecord]::new([System.PlatformNotSupportedException]::new($Name + " runs only on Windows."),"OZOFilesWindowsOnly",[System.Management.Automation.ErrorCategory]::NotImplemented,$Name)
}

# Get-OZOFilesUnwrappedError function
Function Get-OZOFilesUnwrappedError {
    <#
        .SYNOPSIS
        Gets an error record that carries the original .NET exception.
        .DESCRIPTION
        The Get-OZOFilesUnwrappedError function returns ErrorRecord unchanged, unless its exception is a MethodInvocationException (which PowerShell wraps around an exception from a .NET method); then it returns a new error record that holds the inner exception, so that a caller's Catch for a type such as System.IO.FileNotFoundException matches. The function isn't exported.
        .PARAMETER ErrorRecord
        Specifies the error record to unwrap.
        .PARAMETER TargetObject
        Specifies the object the error is about, usually the path.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.Management.Automation.ErrorRecord. This function returns the error record to raise.
    #>

    # Parameters
    [CmdletBinding()]
    [OutputType([System.Management.Automation.ErrorRecord])]
    Param(
        [Parameter(Mandatory=$true)][System.Management.Automation.ErrorRecord]$ErrorRecord,
        [Parameter(Mandatory=$false)][Object]$TargetObject = $null
    )
    # Determine if the exception is a MethodInvocationException that wraps another exception
    If ($ErrorRecord.Exception -is [System.Management.Automation.MethodInvocationException] -and $null -ne $ErrorRecord.Exception.InnerException) {
        # Exception is wrapped; return a new error record with the inner exception
        return [System.Management.Automation.ErrorRecord]::new($ErrorRecord.Exception.InnerException,"OZOFilesIOError",[System.Management.Automation.ErrorCategory]::ReadError,$TargetObject)
    }
    # Exception isn't wrapped; return the error record unchanged
    return $ErrorRecord
}

# Test-OZOFilesReservedDeviceName function
Function Test-OZOFilesReservedDeviceName {
    <#
        .SYNOPSIS
        Determines whether the last part of a path is a reserved Windows device name.
        .DESCRIPTION
        The Test-OZOFilesReservedDeviceName function returns True if the last part of Path (after the last \ or /) is a name that Windows reserves for a device: CON, PRN, AUX, NUL, COM0 to COM9, LPT0 to LPT9, or COM or LPT followed by a superscript 1, 2 or 3. The test ignores case and any extension: it reads the name before the first dot, with trailing spaces removed, so nul.txt and "COM1 .log" are reserved, while CONSOLE.txt and COM10 aren't. Windows can send a write to such a path to the device instead of a file. Folder names earlier in the path aren't tested. It never raises an error. The function isn't exported.
        .PARAMETER Path
        Specifies the path to test. It doesn't have to exist.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.Boolean. This function returns True if the last part of the path is a reserved device name, and otherwise False.
        .LINK
        https://learn.microsoft.com/windows/win32/fileio/naming-a-file
    #>

    # Parameters
    [CmdletBinding()]
    [OutputType([Boolean])]
    Param(
        [Parameter(Mandatory=$true)][AllowEmptyString()][String]$Path
    )
    # Get the last part of the path without System.IO.Path, which throws on some characters in Windows PowerShell 5.1; then the name before the first dot, without trailing spaces
    [String] $leafName = $Path -replace '^.*[\\/]',''
    [String] $baseName = $leafName.Split([Char]'.')[0].TrimEnd([Char]' ')
    # Build the pattern with character codes for the superscript digits (U+00B9, U+00B2, U+00B3), so the module file stays ASCII for Windows PowerShell 5.1
    [String] $superscripts = [String]::new([Char[]]@([Char]0x00B9,[Char]0x00B2,[Char]0x00B3))
    [String] $pattern = '^(CON|PRN|AUX|NUL|COM[0-9' + $superscripts + ']|LPT[0-9' + $superscripts + '])$'
    # Return whether the name is reserved, ignoring case and culture
    return [System.Text.RegularExpressions.Regex]::IsMatch($baseName,$pattern,([System.Text.RegularExpressions.RegexOptions]::IgnoreCase -bor [System.Text.RegularExpressions.RegexOptions]::CultureInvariant))
}

# Resolve-OZOFilesLiteralPath function
Function Resolve-OZOFilesLiteralPath {
    <#
        .SYNOPSIS
        Resolves a literal path to a full file-system path, without following links.
        .DESCRIPTION
        The Resolve-OZOFilesLiteralPath function resolves LiteralPath against the current PowerShell location (not the process's working directory), accepting PowerShell drive and provider-qualified paths, and returns the full file-system path with no trailing separator (except for a root such as C:\). Brackets aren't wildcards. The path doesn't have to exist. A path outside the file system (such as HKCU:\) or a \\?\ or \\.\ device path raises an ArgumentException as a terminating error for the calling statement. The function isn't exported.
        .PARAMETER LiteralPath
        Specifies the path to resolve.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.String. This function returns the full file-system path.
    #>

    # Parameters
    [CmdletBinding()]
    [OutputType([String])]
    Param(
        [Parameter(Mandatory=$true)][String]$LiteralPath
    )
    # Resolve LiteralPath against the PowerShell location, and get the provider it belongs to
    $pathProvider = $null
    $pathDrive    = $null
    [String] $fullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($LiteralPath,[ref]$pathProvider,[ref]$pathDrive)
    # Determine if the path isn't an ordinary, rooted file-system path
    If ($null -eq $pathProvider -or $pathProvider.Name -ne "FileSystem" -or $fullPath -match '^\\\\[?.]\\' -or [System.IO.Path]::IsPathRooted($fullPath) -eq $false) {
        # Path isn't an ordinary file-system path; raise an error
        $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new([System.ArgumentException]::new("'" + $LiteralPath + "' isn't a file-system path."),"OZOFilesNotFileSystemPath",[System.Management.Automation.ErrorCategory]::InvalidArgument,$LiteralPath))
    }
    # Normalise the path, removing . and .. parts
    $fullPath = [System.IO.Path]::GetFullPath($fullPath)
    # Determine if normalising made a device path, as it does from //?/ or //./ (forward slashes)
    If ($fullPath -match '^\\\\[?.]\\') {
        # Path is a device path; raise an error
        $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new([System.ArgumentException]::new("'" + $LiteralPath + "' isn't a file-system path."),"OZOFilesNotFileSystemPath",[System.Management.Automation.ErrorCategory]::InvalidArgument,$LiteralPath))
    }
    # Determine if the path is longer than its root and ends with a separator; if so, remove the separator
    If ($fullPath.Length -gt [System.IO.Path]::GetPathRoot($fullPath).Length) { $fullPath = $fullPath.TrimEnd([System.IO.Path]::DirectorySeparatorChar,[System.IO.Path]::AltDirectorySeparatorChar) }
    # Return the full path
    return $fullPath
}

# Test-OZOFilesEntry function
Function Test-OZOFilesEntry {
    <#
        .SYNOPSIS
        Determines whether anything exists at a full path, without following a link at the end of it.
        .DESCRIPTION
        The Test-OZOFilesEntry function returns True if a file, folder or link (even one whose target is gone) exists at LiteralPath, and False if nothing does. It reads the entry's own attributes, so a link isn't followed. Any other failure, such as access denied, raises the error as a terminating error for the calling statement, so the caller never takes "can't tell" for "nothing there". The function isn't exported.
        .PARAMETER LiteralPath
        Specifies the full file-system path to test.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.Boolean. This function returns True if an entry exists, and False if nothing does.
    #>

    # Parameters
    [CmdletBinding()]
    [OutputType([Boolean])]
    Param(
        [Parameter(Mandatory=$true)][String]$LiteralPath
    )
    # Try to read the entry's own attributes
    Try {
        $null = [System.IO.File]::GetAttributes($LiteralPath)
        # Success; an entry exists, so return True
        return $true
    } Catch [System.IO.FileNotFoundException],[System.IO.DirectoryNotFoundException] {
        # Nothing exists at the path; return False
        return $false
    } Catch {
        # Failure; the entry can't be read, so raise the error in the caller's statement
        $PSCmdlet.ThrowTerminatingError((Get-OZOFilesUnwrappedError -ErrorRecord $_ -TargetObject $LiteralPath))
    }
}

# Test-OZOFilesReparsePoint function
Function Test-OZOFilesReparsePoint {
    <#
        .SYNOPSIS
        Determines whether the entry at a full path is a reparse point, without following it.
        .DESCRIPTION
        The Test-OZOFilesReparsePoint function returns True if the entry at LiteralPath is a reparse point (a junction, symbolic link, mount point or other reparse point), and otherwise False. It reads the entry's own attributes, so a link isn't followed. If the attributes can't be read, including when nothing exists at the path, it raises the original .NET exception (such as System.IO.FileNotFoundException or System.UnauthorizedAccessException) as a terminating error for the calling statement. The function isn't exported.
        .PARAMETER LiteralPath
        Specifies the full file-system path to test.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.Boolean. This function returns True for a reparse point, and otherwise False.
    #>

    # Parameters
    [CmdletBinding()]
    [OutputType([Boolean])]
    Param(
        [Parameter(Mandatory=$true)][String]$LiteralPath
    )
    # Try to read the entry's own attributes
    Try {
        [System.IO.FileAttributes] $entryAttributes = [System.IO.File]::GetAttributes($LiteralPath)
        # Success; return whether the entry is a reparse point
        return (($entryAttributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0)
    } Catch {
        # Failure; the entry is missing or can't be read, so raise the original exception in the caller's statement
        $PSCmdlet.ThrowTerminatingError((Get-OZOFilesUnwrappedError -ErrorRecord $_ -TargetObject $LiteralPath))
    }
}

# Find-OZOFilesChildReparsePoint function
Function Find-OZOFilesChildReparsePoint {
    <#
        .SYNOPSIS
        Writes the full path of each reparse point under a folder, without entering any of them.
        .DESCRIPTION
        The Find-OZOFilesChildReparsePoint function lists the folder's children, hidden and system items included, and writes the full path of each one that is a reparse point to the pipeline as soon as it is found; it then searches each child folder that isn't a reparse point the same way. It never enters a reparse point, so a junction loop or a link that leads elsewhere isn't followed. If a folder can't be listed, it raises the error as a terminating error for the calling statement. The function isn't exported.
        .PARAMETER LiteralPath
        Specifies the full file-system path of the folder to search.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.String. This function writes the full path of each reparse point it finds.
    #>

    # Parameters
    [CmdletBinding()]
    [OutputType([String])]
    Param(
        [Parameter(Mandatory=$true)][String]$LiteralPath
    )
    # Try to list the folder's children, and search them
    Try {
        # Iterate over the children, hidden and system items included
        ForEach ($childItem in @(Get-ChildItem -LiteralPath $LiteralPath -Force -ErrorAction Stop)) {
            # Determine if the child is a reparse point
            If (($childItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
                # Child is a reparse point; write its path, and don't enter it
                $childItem.FullName
            # ElseIf determine if the child is a folder
            } ElseIf ($childItem -is [System.IO.DirectoryInfo]) {
                # Child is a folder; search it
                Find-OZOFilesChildReparsePoint -LiteralPath $childItem.FullName -ErrorAction Stop
            }
        }
    } Catch {
        # Failure; a folder can't be listed, so raise the error in the caller's statement
        $PSCmdlet.ThrowTerminatingError((Get-OZOFilesUnwrappedError -ErrorRecord $_ -TargetObject $LiteralPath))
    }
}

# Get-OZOFilesAccountName function
Function Get-OZOFilesAccountName {
    <#
        .SYNOPSIS
        Gets the account name for a security identifier (SID), or the SID itself.
        .DESCRIPTION
        The Get-OZOFilesAccountName function translates a SID to its account name, such as BUILTIN\Users, in the system's language. If the SID can't be translated (for example, an account that was deleted, or a domain that can't be reached), it returns the SID. Translating a domain SID can ask a domain controller. The function isn't exported.
        .PARAMETER Sid
        Specifies the SID, as a string such as S-1-5-32-545.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.String. This function returns the account name or the SID.
    #>

    # Parameters
    [CmdletBinding()]
    [OutputType([String])]
    Param(
        [Parameter(Mandatory=$true)][String]$Sid
    )
    # Try to translate the SID to an account name
    Try {
        return ([System.Security.Principal.SecurityIdentifier]::new($Sid).Translate([System.Security.Principal.NTAccount]).Value)
    } Catch {
        # Failure; return the SID itself
        Write-Verbose -Message ($Sid + " can't be translated to an account name: " + $_.Exception.Message)
        return $Sid
    }
}

# Get-OZOFilesRuleSignature function
Function Get-OZOFilesRuleSignature {
    <#
        .SYNOPSIS
        Gets a text summary of the explicit access rules of a security object, for comparing two of them.
        .DESCRIPTION
        The Get-OZOFilesRuleSignature function returns one line for each explicit (not inherited) access rule of AclObject, giving the SID, rights, inheritance flags, propagation flags and type as numbers, sorted, so that two objects with the same rules in any order return the same text. The function isn't exported.
        .PARAMETER AclObject
        Specifies the security object.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.String. This function returns the summary.
    #>

    # Parameters
    [CmdletBinding()]
    [OutputType([String])]
    Param(
        [Parameter(Mandatory=$true)][System.Security.AccessControl.FileSystemSecurity]$AclObject
    )
    # Collect one line for each explicit rule, read as SIDs so that no translation can fail
    [System.Collections.Generic.List[String]] $ruleLines = @()
    ForEach ($accessRule in @($AclObject.GetAccessRules($true,$false,[System.Security.Principal.SecurityIdentifier]))) {
        $ruleLines.Add(($accessRule.IdentityReference.Value + "|" + [Int32]$accessRule.FileSystemRights + "|" + [Int32]$accessRule.InheritanceFlags + "|" + [Int32]$accessRule.PropagationFlags + "|" + [Int32]$accessRule.AccessControlType))
    }
    # Sort the lines and return them as one string
    $ruleLines.Sort([System.StringComparer]::Ordinal)
    return ($ruleLines -join "`n")
}

# New-OZOFilesDirectoryWithAcl function
Function New-OZOFilesDirectoryWithAcl {
    <#
        .SYNOPSIS
        Creates a folder with an access control list in one step.
        .DESCRIPTION
        The New-OZOFilesDirectoryWithAcl function creates the folder at LiteralPath, and any missing parent folders, with Security applied as they are created: with [System.IO.Directory]::CreateDirectory(String, DirectorySecurity) on .NET Framework (Windows PowerShell 5.1), and with [System.IO.FileSystemAclExtensions]::Create on .NET 6 and later (PowerShell 7). If a folder already exists at the path, .NET returns it without applying Security, so the caller must check first and verify afterwards. LiteralPath must be a full file-system path. If the folder can't be created, the function raises the error as a terminating error for the calling statement. New-OZODirectoryWithSecurity uses it; it is a wrapper around static .NET calls so that the unit tests can guard it. The function isn't exported.
        .PARAMETER LiteralPath
        Specifies the full path of the folder to create.
        .PARAMETER Security
        Specifies the access control list to create the folder with.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        None. This function returns no output.
    #>

    # Parameters
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Private wrapper around a static .NET call; New-OZODirectoryWithSecurity, its only caller, calls ShouldProcess first.')]
    [CmdletBinding()]
    [OutputType([Void])]
    Param(
        [Parameter(Mandatory=$true)][String]$LiteralPath,
        [Parameter(Mandatory=$true)][System.Security.AccessControl.DirectorySecurity]$Security
    )
    # Try to create the folder with its access control list
    Try {
        # Determine if .NET Framework's CreateDirectory accepts an access control list (Windows PowerShell 5.1); .NET 6 and later moved that to FileSystemAclExtensions (PowerShell 7)
        If ($null -ne [System.IO.Directory].GetMethod("CreateDirectory",[Type[]]@([String],[System.Security.AccessControl.DirectorySecurity]))) {
            # .NET Framework; create the folder with its access control list
            $null = [System.IO.Directory]::CreateDirectory($LiteralPath,$Security)
        } Else {
            # .NET 6 or later; create the folder with its access control list (a function resolves this type when it runs, so Windows PowerShell 5.1 never sees it)
            [System.IO.FileSystemAclExtensions]::Create([System.IO.DirectoryInfo]::new($LiteralPath),$Security)
        }
    } Catch {
        # Failure; raise the original exception in the caller's statement
        $PSCmdlet.ThrowTerminatingError((Get-OZOFilesUnwrappedError -ErrorRecord $_ -TargetObject $LiteralPath))
    }
}

# Find-OZOFilesPathReparsePoint function
Function Find-OZOFilesPathReparsePoint {
    <#
        .SYNOPSIS
        Gets the first reparse point among a full path and its parent folders.
        .DESCRIPTION
        The Find-OZOFilesPathReparsePoint function checks the entry at LiteralPath and then each parent folder up to the root, taken from the text of the path so that no link is followed, and returns the full path of the first one that is a reparse point. It returns nothing if none is. If an entry can't be read, including when it doesn't exist, it raises the original .NET exception as a terminating error for the calling statement. New-OZODirectoryWithSecurity uses it. The function isn't exported.
        .PARAMETER LiteralPath
        Specifies the full file-system path to check.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.String. This function returns the full path of the first reparse point, or nothing.
    #>

    # Parameters
    [CmdletBinding()]
    [OutputType([String])]
    Param(
        [Parameter(Mandatory=$true)][String]$LiteralPath
    )
    # Iterate over the path and its parents, nearest first, until past the root
    [String] $checkPath = $LiteralPath
    While ([String]::IsNullOrEmpty($checkPath) -eq $false) {
        # Determine if the entry is a reparse point; if so, return its path
        If ((Test-OZOFilesReparsePoint -LiteralPath $checkPath -ErrorAction Stop) -eq $true) { return $checkPath }
        # Go up one folder
        $checkPath = [System.IO.Path]::GetDirectoryName($checkPath)
    }
}

# Test-OZOFilesCreatedDirectory function
Function Test-OZOFilesCreatedDirectory {
    <#
        .SYNOPSIS
        Determines whether a folder that was just created has the access control list it was created with.
        .DESCRIPTION
        The Test-OZOFilesCreatedDirectory function reads the access control list of the folder at LiteralPath and returns True if it has exactly the explicit entries of Security, is protected from inheritance when Security is, and has the owner that Security names; when Security names no owner, the owner must be Administrators (S-1-5-32-544), SYSTEM (S-1-5-18) or the account running the session. Otherwise it returns False, meaning that another account created or changed the folder first. If the access control list can't be read, it raises the error as a terminating error for the calling statement. New-OZODirectoryWithSecurity uses it. The function isn't exported.
        .PARAMETER LiteralPath
        Specifies the full file-system path of the folder.
        .PARAMETER Security
        Specifies the access control list the folder was created with.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.Boolean. This function returns True if the folder matches, and otherwise False.
    #>

    # Parameters
    [CmdletBinding()]
    [OutputType([Boolean])]
    Param(
        [Parameter(Mandatory=$true)][String]$LiteralPath,
        [Parameter(Mandatory=$true)][System.Security.AccessControl.DirectorySecurity]$Security
    )
    # Read the folder's access control list, and the owners that Security names and the folder has
    $createdAcl  = Get-Acl -LiteralPath $LiteralPath -ErrorAction Stop
    $wantedOwner = $Security.GetOwner([System.Security.Principal.SecurityIdentifier])
    $actualOwner = $createdAcl.GetOwner([System.Security.Principal.SecurityIdentifier])
    # Determine if the explicit entries or the protection differ
    If ((Get-OZOFilesRuleSignature -AclObject $createdAcl) -ne (Get-OZOFilesRuleSignature -AclObject $Security) -or ($Security.AreAccessRulesProtected -eq $true -and $createdAcl.AreAccessRulesProtected -eq $false)) {
        # Entries or protection differ; return False
        return $false
    }
    # Determine if the folder has no owner that can be read
    If ($null -eq $actualOwner) {
        # Owner can't be read; return False
        return $false
    }
    # Determine if Security names an owner
    If ($null -ne $wantedOwner) {
        # Security names an owner; return whether the folder has it
        return ($actualOwner.Value -eq $wantedOwner.Value)
    }
    # Security names no owner; return whether the owner is Administrators, SYSTEM or the account running the session, because another owner keeps the right to change the entries
    return (@("S-1-5-32-544","S-1-5-18",[System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value) -contains $actualOwner.Value)
}

# Get-OZOFilesOwnerSid function
Function Get-OZOFilesOwnerSid {
    <#
        .SYNOPSIS
        Gets the owner of a file or folder as a security identifier (SID).
        .DESCRIPTION
        The Get-OZOFilesOwnerSid function reads the access control list of the entry at LiteralPath and returns its owner as a SID string, such as S-1-5-32-544, so that no translation to an account name can fail. If the access control list can't be read, including when the entry doesn't exist, it raises the error as a terminating error for the calling statement; if it names no owner, it raises an InvalidOperationException. New-OZODirectoryWithSecurity uses it; it is a function so that the unit tests can replace it. The function isn't exported.
        .PARAMETER LiteralPath
        Specifies the full file-system path of the file or folder.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.String. This function returns the owner's SID.
    #>

    # Parameters
    [CmdletBinding()]
    [OutputType([String])]
    Param(
        [Parameter(Mandatory=$true)][String]$LiteralPath
    )
    # Try to read the owner as a SID
    Try {
        $ownerSid = (Get-Acl -LiteralPath $LiteralPath -ErrorAction Stop).GetOwner([System.Security.Principal.SecurityIdentifier])
        # Determine if the access control list names no owner
        If ($null -eq $ownerSid) {
            # No owner; raise an error
            $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new("'" + $LiteralPath + "' has no owner in its access control list."),"OZOFilesNoOwner",[System.Management.Automation.ErrorCategory]::InvalidData,$LiteralPath))
        }
        # Owner found; return its SID
        return $ownerSid.Value
    } Catch {
        # Failure; raise the original error in the caller's statement
        $PSCmdlet.ThrowTerminatingError((Get-OZOFilesUnwrappedError -ErrorRecord $_ -TargetObject $LiteralPath))
    }
}

# FUNCTIONS

# Get-OZOAclWriter function
Function Get-OZOAclWriter {
    <#
        .SYNOPSIS
        Gets the accounts, other than Administrators and SYSTEM, that the permissions of a file or folder allow to change it.
        .DESCRIPTION
        The Get-OZOAclWriter function reads the access control list of a file or folder, or takes one that you supply, and returns an object for each account that an Allow entry gives a write-type right: WriteData, AppendData, WriteExtendedAttributes, DeleteSubdirectoriesAndFiles, WriteAttributes, Delete, ChangePermissions, TakeOwnership, GENERIC_ALL or GENERIC_WRITE. Inherited entries are included. Entries for Administrators (S-1-5-32-544), SYSTEM (S-1-5-18), CREATOR OWNER (S-1-3-0, which only stands in for the creator of each new item) and OWNER RIGHTS (S-1-3-4, which limits an owner) are left out, and Deny entries are ignored rather than subtracted. The owner, if it isn't Administrators or SYSTEM, is returned too when it can write: an owner can always change the permissions (ChangePermissions), unless an OWNER RIGHTS entry applies to the item, in which case the owner has only the rights that the OWNER RIGHTS Allow entries grant. Each account is returned once, in the order of the entries, and an owner that no entry lets write comes last. Each object has a Sid property and a Name property (the account name in the system's language, such as BUILTIN\Users, or the SID if it can't be translated). With IdentityFilter, only the listed SIDs are returned; with ExcludeInheritOnly, entries that apply only to the items inside a folder, not to the folder itself, are ignored; with Right, a different set of rights counts as writing. If the access control list can't be read, including when the path doesn't exist, the function raises the error as a terminating error. The function runs only on Windows.
        .PARAMETER LiteralPath
        Specifies the path of the file or folder whose access control list to read. Characters such as [ and ] are taken literally. You can pipe paths, or objects with a PSPath property such as the output of Get-ChildItem, to this parameter.
        .PARAMETER AclObject
        Specifies an access control list to inspect, such as the output of Get-Acl, instead of reading one from a path.
        .PARAMETER IdentityFilter
        Specifies the SIDs to report, such as S-1-5-32-545 (Users), S-1-5-11 (Authenticated Users), S-1-1-0 (Everyone) and S-1-5-4 (INTERACTIVE). Accounts with other SIDs aren't returned. Administrators, SYSTEM, CREATOR OWNER and OWNER RIGHTS are never returned, even if they are listed.
        .PARAMETER ExcludeInheritOnly
        Ignores entries that apply only to the items inside a folder (inherit-only entries), so that only entries that apply to the file or folder itself count.
        .PARAMETER Right
        Specifies the rights that count as writing, instead of the default set; for example "WriteData, AppendData, ChangePermissions, TakeOwnership". An entry counts if it grants any of them. The owner's implicit right counts only if Right includes ChangePermissions.
        .EXAMPLE
        Get-OZOAclWriter -LiteralPath $env:ProgramData
        This command returns each account, other than Administrators and SYSTEM, that can change the ProgramData folder.
        .EXAMPLE
        Get-OZOAclWriter -AclObject (Get-Acl -LiteralPath $env:ProgramData) -IdentityFilter "S-1-5-32-545","S-1-5-11","S-1-1-0","S-1-5-4" -ExcludeInheritOnly | Select-Object -ExpandProperty Name
        This command returns the names of the broad groups (Users, Authenticated Users, Everyone and INTERACTIVE) that can change the ProgramData folder itself.
        .INPUTS
        System.String. You can pipe a path to this function.
        .OUTPUTS
        System.Management.Automation.PSCustomObject. This function returns an object with Sid and Name properties for each account that can change the item. The objects have the type name OZOAclWriter.
        .LINK
        https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/blob/main/Documentation/Get-OZOAclWriter.md
        .NOTES
        Translating a domain account's SID to a name can ask a domain controller, which takes time if one can't be reached. The function reports what the entries allow; it doesn't work out effective access, so a Deny entry doesn't hide an account.
    #>

    # Parameters
    [CmdletBinding(DefaultParameterSetName="LiteralPath")]
    [OutputType([PSCustomObject])]
    Param(
        [Parameter(Mandatory=$true,ParameterSetName="LiteralPath",ValueFromPipeline=$true,ValueFromPipelineByPropertyName=$true,HelpMessage="Specifies the path of the file or folder whose access control list to read.")][Alias("PSPath")][ValidateNotNullOrEmpty()][String]$LiteralPath,
        [Parameter(Mandatory=$true,ParameterSetName="AclObject",HelpMessage="Specifies an access control list to inspect, instead of reading one from a path.")][System.Security.AccessControl.FileSystemSecurity]$AclObject,
        [Parameter(Mandatory=$false,HelpMessage="Specifies the SIDs to report.")][ValidatePattern('^S-\d+(-\d+)+$')][String[]]$IdentityFilter,
        [Parameter(Mandatory=$false,HelpMessage="Ignores entries that apply only to the items inside a folder.")][Switch]$ExcludeInheritOnly,
        [Parameter(Mandatory=$false,HelpMessage="Specifies the rights that count as writing, instead of the default set.")][System.Security.AccessControl.FileSystemRights]$Right
    )
    # Check the platform once, before any input
    Begin {
        # Determine if the session isn't on Windows
        If ((Test-OZOFilesWindows) -eq $false) {
            # Not Windows; raise an error
            $PSCmdlet.ThrowTerminatingError((Get-OZOFilesPlatformError -Name $MyInvocation.MyCommand.Name))
        }
        # Set the rights that count as writing, as an unsigned number, because generic rights read as negative numbers: the default set, or the rights in Right
        [Int64] $writeMask = 1343029590
        # Determine if Right was specified; if so, use it instead
        If ($PSBoundParameters.ContainsKey("Right") -eq $true) { $writeMask = [Int64][BitConverter]::ToUInt32([BitConverter]::GetBytes([Int32]$Right),0) }
        # Set the SIDs that are never reported: Administrators, SYSTEM, CREATOR OWNER and OWNER RIGHTS
        [String[]] $skippedSids = @("S-1-5-32-544","S-1-5-18","S-1-3-0","S-1-3-4")
    }
    # Process each path from the parameter or the pipeline, or the access control list
    Process {
        # Determine if a path was given
        If ($PSCmdlet.ParameterSetName -eq "LiteralPath") {
            # Path was given; try to read its access control list
            Try {
                $AclObject = Get-Acl -LiteralPath $LiteralPath -ErrorAction Stop
                # Success
            } Catch {
                # Failure; the access control list can't be read, so raise the error
                $PSCmdlet.ThrowTerminatingError($_)
            }
        }
        # Create a list of the SIDs already reported, so that each account is returned once
        [System.Collections.Generic.List[String]] $foundSids = @()
        # Iterate over the explicit and inherited entries, read as SIDs so that no translation can fail and the result doesn't depend on the system language
        ForEach ($accessRule in @($AclObject.GetAccessRules($true,$true,[System.Security.Principal.SecurityIdentifier]))) {
            [String] $ruleSid = $accessRule.IdentityReference.Value
            # Determine if the entry is a Deny entry, for an account that is never reported, outside IdentityFilter, or already found; if so, skip it
            If ($accessRule.AccessControlType -ne [System.Security.AccessControl.AccessControlType]::Allow -or $skippedSids -contains $ruleSid -or ($PSBoundParameters.ContainsKey("IdentityFilter") -eq $true -and $IdentityFilter -notcontains $ruleSid) -or $foundSids.Contains($ruleSid) -eq $true) { continue }
            # Determine if ExcludeInheritOnly was specified and the entry applies only to the items inside the folder; if so, skip it
            If ($ExcludeInheritOnly -eq $true -and ($accessRule.PropagationFlags -band [System.Security.AccessControl.PropagationFlags]::InheritOnly) -ne 0) { continue }
            # Read the entry's rights as an unsigned number; generic rights read as negative numbers
            [Int64] $ruleMask = [Int64][BitConverter]::ToUInt32([BitConverter]::GetBytes([Int32]$accessRule.FileSystemRights),0)
            # Determine if the entry grants any right that counts as writing
            If (($ruleMask -band $writeMask) -ne 0) {
                # Entry lets the account write; record it, and return an object with its SID and name
                $foundSids.Add($ruleSid)
                [PSCustomObject]@{
                    PSTypeName = "OZOAclWriter"
                    Sid        = $ruleSid
                    Name       = (Get-OZOFilesAccountName -Sid $ruleSid)
                }
            }
        }
        # Get the owner, which has implicit rights unless OWNER RIGHTS entries replace them; an access control list built in memory may name none
        $ownerSid = $AclObject.GetOwner([System.Security.Principal.SecurityIdentifier])
        # Determine if there is an owner that isn't Administrators or SYSTEM, is within IdentityFilter, and isn't already found
        If ($null -ne $ownerSid -and $skippedSids -notcontains $ownerSid.Value -and ($PSBoundParameters.ContainsKey("IdentityFilter") -eq $false -or $IdentityFilter -contains $ownerSid.Value) -and $foundSids.Contains($ownerSid.Value) -eq $false) {
            # Control variables: whether an OWNER RIGHTS entry applies to the item itself (which removes the implicit rights), and the rights OWNER RIGHTS Allow entries grant
            [Boolean] $hasOwnerRights = $false
            [Int64]   $ownerMask      = 0
            # Iterate over the OWNER RIGHTS entries
            ForEach ($accessRule in @($AclObject.GetAccessRules($true,$true,[System.Security.Principal.SecurityIdentifier]) | Where-Object { $_.IdentityReference.Value -eq "S-1-3-4" })) {
                [Boolean] $isInheritOnly = (($accessRule.PropagationFlags -band [System.Security.AccessControl.PropagationFlags]::InheritOnly) -ne 0)
                # Determine if the entry applies to the item itself; if so, the owner's implicit rights are replaced
                If ($isInheritOnly -eq $false) { $hasOwnerRights = $true }
                # Determine if the entry is an Allow entry that counts (ExcludeInheritOnly skips inherit-only entries); if so, add its rights, read as an unsigned number
                If ($accessRule.AccessControlType -eq [System.Security.AccessControl.AccessControlType]::Allow -and ($ExcludeInheritOnly -eq $false -or $isInheritOnly -eq $false)) { $ownerMask = $ownerMask -bor [Int64][BitConverter]::ToUInt32([BitConverter]::GetBytes([Int32]$accessRule.FileSystemRights),0) }
            }
            # Determine if no OWNER RIGHTS entry applies to the item; then the owner has the implicit ReadPermissions and ChangePermissions rights too
            If ($hasOwnerRights -eq $false) { $ownerMask = $ownerMask -bor [Int64]([System.Security.AccessControl.FileSystemRights]"ReadPermissions, ChangePermissions") }
            # Determine if the owner's rights include any right that counts as writing
            If (($ownerMask -band $writeMask) -ne 0) {
                # Owner can write; record it, and return an object with its SID and name
                $foundSids.Add($ownerSid.Value)
                [PSCustomObject]@{
                    PSTypeName = "OZOAclWriter"
                    Sid        = $ownerSid.Value
                    Name       = (Get-OZOFilesAccountName -Sid $ownerSid.Value)
                }
            }
        }
    }
}

# Get-OZOChildWriteTime function
Function Get-OZOChildWriteTime {
    <#
        .SYNOPSIS
        Gets the newest or oldest write time of the items in a folder.
        .DESCRIPTION
        The Get-OZOChildWriteTime function returns the newest last write time of the files and subfolders in a folder, searching all its subfolders, or the oldest when you use the Oldest parameter. The folder's own write time isn't included. Hidden items are skipped unless you use the Force parameter, which also accepts a hidden path; system items that aren't hidden are always included. If the path is a file, the function returns the file's own write time. If the path doesn't exist or can't be read, or the folder has no items (or, without Force, only hidden items), the function returns 1970-01-01 00:00:00, with or without Oldest.
        .PARAMETER Oldest
        Returns the oldest write time instead of the newest.
        .PARAMETER Path
        Specifies the folder to inspect. The default is the current location. Characters such as [ and ] are wildcard characters.
        .PARAMETER LiteralPath
        Specifies the folder to inspect. Characters such as [ and ] are taken literally. The aliases are PSPath and LP. You can't pipe objects to this parameter.
        .PARAMETER Force
        Includes hidden items under the folder, and accepts a hidden folder or file as the path, as Get-Item -Force does. Without it, hidden items are skipped, and a hidden path is treated as one that doesn't exist.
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
        .EXAMPLE
        Get-OZOChildWriteTime -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "Lab [1]") -Force
        This command gets the newest write time of the items in the folder named Lab [1] in the temporary folder, including hidden items.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.DateTime. This function returns the newest or oldest write time, or 1970-01-01 00:00:00 if the path can't be read or has no items.
        .LINK
        https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/blob/main/Documentation/Get-OZOChildWriteTime.md
        .NOTES
        Folders under the folder that can't be read are written to the error stream and skipped. Characters such as [ and ] in Path are treated as wildcard characters; use LiteralPath to take them literally.
    #>

    # Parameters
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSShouldProcess', '', Justification = 'Read-only function; SupportsShouldProcess is kept only so that callers passing -WhatIf or -Confirm, which version 1.1.0 accepted, keep working.')]
    [CmdLetBinding(SupportsShouldProcess = $true,DefaultParameterSetName="Path")]
    [OutputType([DateTime])]
    Param(
        [Parameter(Mandatory=$false,HelpMessage="Returns the oldest write time instead of the newest.")][Switch]$Oldest,
        [Parameter(Mandatory=$false,Position=0,ParameterSetName="Path",HelpMessage="Specifies the folder to inspect. The default is the current location.")][String]$Path = (Get-Location),
        [Parameter(Mandatory=$true,ParameterSetName="LiteralPath",HelpMessage="Specifies the folder to inspect, taken literally.")][Alias("PSPath","LP")][String]$LiteralPath,
        [Parameter(Mandatory=$false,HelpMessage="Includes hidden and system items under the folder.")][Switch]$Force
    )
    # Set starting values: 1970-01-01 for the newest write time, and now for the oldest
    [DateTime] $newestChildWriteTime = (Get-Date -Year 1970 -Month 01 -Day 01 -Hour 00 -Minute 00 -Second 00)
    [DateTime] $oldestChildWriteTime = (Get-Date)
    # Declare the children of the path, recursively
    [Object[]] $childItems = @()
    # Determine if LiteralPath was specified
    If ($PSCmdlet.ParameterSetName -eq "LiteralPath") {
        # LiteralPath was specified; determine if the path exists and is readable, taking it literally (with Force, also when the path itself is hidden); if so, get its children, with hidden and system items if Force was specified
        If ((Test-OZOPath -LiteralPath $LiteralPath) -eq $true -or ($Force -eq $true -and (Test-OZOFilesReadable -LiteralPath $LiteralPath -Force) -eq $true)) { $childItems = @(Get-ChildItem -Recurse -LiteralPath $LiteralPath -Force:$Force) }
    # ElseIf determine if the path exists and is readable (with Force, also when the path itself is hidden); if so, get its children, with hidden and system items if Force was specified
    } ElseIf ((Test-OZOPath -Path $Path) -eq $true -or ($Force -eq $true -and (Test-OZOFilesReadable -Path $Path -Force) -eq $true)) {
        # Path exists and is readable; get its children
        $childItems = @(Get-ChildItem -Recurse -Path $Path -Force:$Force)
    }
    # Determine if the path has children; an empty folder, or one with only hidden items, returns 1970-01-01 (Test-OZOPath calls an empty folder readable since 1.4.0)
    If ($childItems.Count -gt 0) {
        # Path has children; iterate over them
        ForEach ($childItem in $childItems) {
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
        # Path does not exist, is not readable, or has no children; return 1970-01-01 00:00:00
        return $newestChildWriteTime
    }
}

# Get-OZODirectorySummary function
Function Get-OZODirectorySummary {
    <#
        .SYNOPSIS
        Gets a summary of a folder and everything under it.
        .DESCRIPTION
        The Get-OZODirectorySummary function returns an OZODirectorySummary object that summarises a folder and everything under it: the total size of its files in bytes, the newest last write time, the items whose full path has at least LongLength characters, the items that couldn't be read, and the security identifiers (SIDs) in the access rules of the folder and in the explicit (not inherited) access rules of the items under it. Hidden items are skipped unless you use the Force parameter, which also accepts a hidden folder as the path; system items that aren't hidden are always included. Check the object's Validates property first: if it is False, the path doesn't exist or can't be read, an Error event naming the path was written to the event log, and the other properties keep their default values.
        .PARAMETER LongLength
        Specifies the number of characters from which a full path counts as long. The default is 256.
        .PARAMETER Path
        Specifies the folder to summarise. Characters such as [ and ] are wildcard characters.
        .PARAMETER LiteralPath
        Specifies the folder to summarise. Characters such as [ and ] are taken literally. The aliases are PSPath and LP. You can't pipe objects to this parameter.
        .PARAMETER Force
        Includes hidden items under the folder, and accepts a hidden folder as the path, as Get-Item -Force does. Without it, hidden items are skipped, and a hidden folder given as the path is treated as one that doesn't exist.
        .EXAMPLE
        Get-OZODirectorySummary -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example")
        This command summarises the OZOFiles-Docs-Example folder in the temporary folder, and everything under it.
        .EXAMPLE
        (Get-OZODirectorySummary -Path (Join-Path -Path $env:TEMP -ChildPath "OZOFiles-Docs-Example") -LongLength 80).longPaths | Select-Object -ExpandProperty FullName
        This command lists the items under the OZOFiles-Docs-Example folder whose full path has 80 characters or more.
        .EXAMPLE
        Get-OZODirectorySummary -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "Lab [1]") -Force
        This command summarises the folder named Lab [1] in the temporary folder, including hidden items.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        OZODirectorySummary. This function returns an OZODirectorySummary object.
        .LINK
        https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/blob/main/Documentation/Get-OZODirectorySummary.md
        .NOTES
        When the path doesn't exist or can't be read, an Error event that contains the path is written through OZOLogger: to the One Zero One provider when it is available, and otherwise to the Microsoft-Windows-PowerShell provider with event ID 4100. Folders under the folder that can't be listed are written to the error stream and skipped. Characters such as [ and ] in Path are treated as wildcard characters; use LiteralPath to take them literally.
    #>

    # Parameters
    [CmdLetBinding(DefaultParameterSetName="Path")] Param (
        [Parameter(Mandatory=$false,Position=0,HelpMessage="Specifies the number of characters from which a full path counts as long. The default is 256.")][Int32]$LongLength = 256,
        [Parameter(Mandatory=$true,Position=1,ParameterSetName="Path",HelpMessage="Specifies the folder to summarise.")][String]$Path,
        [Parameter(Mandatory=$true,ParameterSetName="LiteralPath",HelpMessage="Specifies the folder to summarise, taken literally.")][Alias("PSPath","LP")][String]$LiteralPath,
        [Parameter(Mandatory=$false,HelpMessage="Includes hidden and system items under the folder.")][Switch]$Force
    )
    # Determine if LiteralPath was specified
    If ($PSCmdlet.ParameterSetName -eq "LiteralPath") {
        # LiteralPath was specified; create an OZODirectorySummary object that takes the path literally, and return it
        return [OZODirectorySummary]::new($LongLength,$LiteralPath,$true,[Boolean]$Force)
    } Else {
        # Path was specified; create an OZODirectorySummary object and return it
        return [OZODirectorySummary]::new($LongLength,$Path,$false,[Boolean]$Force)
    }
}

# Get-OZOFileIsLocked function
Function Get-OZOFileIsLocked {
    <#
        .SYNOPSIS
        Determines whether a file is locked, so that it can't be opened for writing.
        .DESCRIPTION
        The Get-OZOFileIsLocked function tries to open each file for writing, closes it straight away, and returns True if the file can't be opened, which usually means that another process has it open. It returns False when the file opens, for a folder, and for a path that doesn't exist or whose item can't be read. A read-only file, or a file that you don't have permission to write, also returns True. The function returns one Boolean for each path, in order, whether the paths come from the Path parameter or the pipeline.
        .PARAMETER Path
        Specifies the paths of the files to check. Characters such as [ and ] are wildcard characters. You can pipe strings, or file objects such as the output of Get-ChildItem, to this parameter.
        .PARAMETER LiteralPath
        Specifies the paths of the files to check. Characters such as [ and ] are taken literally. The alias is LP. You can't pipe objects to this parameter.
        .EXAMPLE
        Get-OZOFileIsLocked -Path (Join-Path -Path $env:TEMP -ChildPath "example.txt")
        This command returns True if example.txt in the temporary folder can't be opened for writing, for example because another process has it open, and otherwise False.
        .EXAMPLE
        Get-ChildItem -Path $env:TEMP -File | Get-OZOFileIsLocked
        This command returns one Boolean for each file in the temporary folder, in the order that Get-ChildItem lists them.
        .EXAMPLE
        Get-OZOFileIsLocked -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "report [1].txt")
        This command checks the file named report [1].txt in the temporary folder.
        .INPUTS
        System.String[]. You can pipe paths to this function.
        .INPUTS
        System.IO.FileInfo. You can pipe objects that have a FullName or PSPath property, such as the output of Get-ChildItem, to this function.
        .OUTPUTS
        System.Boolean. This function returns True for each file that can't be opened for writing, and otherwise False.
        .LINK
        https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/blob/main/Documentation/Get-OZOFileIsLocked.md
        .NOTES
        Characters such as [ and ] in Path are treated as wildcard characters; use LiteralPath to take them literally. Objects piped to the function bind to Path, as in earlier versions, so their paths are read as wildcards too; for files whose names contain [ or ], pass the full names to LiteralPath instead, such as Get-OZOFileIsLocked -LiteralPath (Get-ChildItem -Path $env:TEMP -File).FullName.
    #>

    # Parameters
    [CmdletBinding(DefaultParameterSetName="Path")]
    [OutputType([Boolean])]
    Param(
        [Parameter(Mandatory=$true,Position=0,ParameterSetName="Path",ValueFromPipeline=$true,ValueFromPipelineByPropertyName=$true,HelpMessage="Specifies the paths of the files to check. You can pipe strings, or file objects such as the output of Get-ChildItem, to this parameter.")][Alias("FullName","PSPath")][String[]]$Path,
        [Parameter(Mandatory=$true,ParameterSetName="LiteralPath",HelpMessage="Specifies the paths of the files to check, taken literally.")][Alias("LP")][String[]]$LiteralPath
    )
    # Process each path from the parameter or the pipeline
    Process {
        # Determine if LiteralPath was specified; if so, check its paths
        If ($PSCmdlet.ParameterSetName -eq "LiteralPath") { $Path = $LiteralPath }
        # Iterate over the paths; return one result for each
        ForEach ($pathElement in $Path) {
            # Try to get the item
            Try {
                # Determine if LiteralPath was specified
                If ($PSCmdlet.ParameterSetName -eq "LiteralPath") {
                    # LiteralPath was specified; get the item, taking the path literally
                    $Item = (Get-Item -LiteralPath $pathElement -ErrorAction Stop)
                } Else {
                    # Path was specified; get the item, reading wildcard characters
                    $Item = (Get-Item -Path $pathElement -ErrorAction Stop)
                }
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
        Specifies the path of the file to convert. Characters such as [ and ] are wildcard characters. You can pipe a path to this parameter.
        .PARAMETER LiteralPath
        Specifies the path of the file to convert. Characters such as [ and ] are taken literally. The aliases are PSPath and LP. You can't pipe objects to this parameter.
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
        .EXAMPLE
        Get-OZOFileToBase64 -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "report [1].txt")
        This command returns the contents of the file named report [1].txt in the temporary folder as a Base64 string.
        .INPUTS
        System.String. You can pipe a path to this function.
        .OUTPUTS
        System.String. This function returns the Base64 string, or "File not found".
        .LINK
        https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/blob/main/Documentation/Get-OZOFileToBase64.md
        .NOTES
        The whole file is read into memory. Characters such as [ and ] in Path are treated as wildcard characters; use LiteralPath to take them literally.
    #>

    # Parameters
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSShouldProcess', '', Justification = 'Read-only function; SupportsShouldProcess is kept only so that callers passing -WhatIf or -Confirm, which version 1.1.0 accepted, keep working.')]
    [CmdLetBinding(SupportsShouldProcess = $true,DefaultParameterSetName="Path")]
    [OutputType([String])]
    Param(
        [Parameter(Mandatory=$true,Position=0,ParameterSetName="Path",HelpMessage="Specifies the path of the file to convert. You can pipe a path to this parameter.",ValueFromPipeline=$true)][String]$Path,
        [Parameter(Mandatory=$true,ParameterSetName="LiteralPath",HelpMessage="Specifies the path of the file to convert, taken literally.")][Alias("PSPath","LP")][String]$LiteralPath
    )
    # Process each path from the parameter or the pipeline
    Process {
        # Control variable; "File not found" unless the file is read
        [String] $Result = "File not found"
        # Determine if LiteralPath was specified; if so, use it in messages
        If ($PSCmdlet.ParameterSetName -eq "LiteralPath") { $Path = $LiteralPath }
        # Try to get the item and read it
        Try {
            # Determine if LiteralPath was specified
            If ($PSCmdlet.ParameterSetName -eq "LiteralPath") {
                # LiteralPath was specified; get the item, taking the path literally
                $Item = Get-Item -LiteralPath $LiteralPath -ErrorAction Stop
            } Else {
                # Path was specified; get the item, reading wildcard characters
                $Item = Get-Item -Path $Path -ErrorAction Stop
            }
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

# Get-OZOReparsePoint function
Function Get-OZOReparsePoint {
    <#
        .SYNOPSIS
        Gets the junctions, symbolic links and other reparse points at a path, and optionally above and under it.
        .DESCRIPTION
        The Get-OZOReparsePoint function returns the full path of the item at LiteralPath if it is a reparse point (a junction, symbolic link, mount point or other reparse point, such as a cloud placeholder file). With Ancestors, it also returns each parent folder up to the root that is a reparse point, nearest first; the parents come from the text of the path, so a link along the way isn't followed. With Recurse, it also returns every reparse point under a folder, hidden and system items included, without entering any of them, so a junction loop or a link that leads elsewhere is never followed. The paths are returned in that order, each as soon as it is found, so Select-Object -First 1 stops the search early. If nothing is a reparse point, the function returns nothing. The function fails closed: if any entry it checks can't be read, including when LiteralPath or a parent doesn't exist, or a folder under it can't be listed, it raises the original error (for example System.IO.FileNotFoundException, System.IO.DirectoryNotFoundException or System.UnauthorizedAccessException) as a terminating error, so that "can't tell" is never taken for "no link". The function runs only on Windows.
        .PARAMETER LiteralPath
        Specifies the path of the item to check. A relative path is resolved against the current PowerShell location, and characters such as [ and ] are taken literally. You can pipe paths, or objects with a PSPath property such as the output of Get-ChildItem, to this parameter.
        .PARAMETER Ancestors
        Also checks each parent folder of the item, up to the root.
        .PARAMETER Recurse
        Also checks everything under the item, if it is a folder that isn't itself a reparse point.
        .EXAMPLE
        Get-OZOReparsePoint -LiteralPath "C:\Builds\Staging" -Ancestors -Recurse
        This command returns the path of each junction or link that is the Staging folder, one of its parents, or anything under it. It returns nothing if there are none.
        .EXAMPLE
        Get-OZOReparsePoint -LiteralPath "C:\Builds" -Recurse | Select-Object -First 1
        This command returns the first reparse point it finds under C:\Builds, and stops searching.
        .EXAMPLE
        Try { [Boolean]$isLinked = @(Get-OZOReparsePoint -LiteralPath $Path).Count -gt 0 } Catch [System.IO.FileNotFoundException],[System.IO.DirectoryNotFoundException] { [Boolean]$isLinked = $false }
        This command treats a path where nothing exists as not linked, while any other failure, such as access denied, still stops the caller.
        .INPUTS
        System.String. You can pipe a path to this function.
        .OUTPUTS
        System.String. This function returns the full path of each reparse point, with no trailing separator.
        .LINK
        https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/blob/main/Documentation/Get-OZOReparsePoint.md
        .NOTES
        Each entry's own attributes are read, so a link at the end of a path isn't followed. The function can't stop a reparse point from appearing after it has checked: an account that can write to a folder can turn an empty folder inside it into a junction at any time, so check again just before each elevated write. Some redirections aren't reparse points and aren't found: hard links to files, and drive letters created with subst or mapped to a network share.
    #>

    # Parameters
    [CmdletBinding()]
    [OutputType([String])]
    Param(
        [Parameter(Mandatory=$true,ValueFromPipeline=$true,ValueFromPipelineByPropertyName=$true,HelpMessage="Specifies the path of the item to check.")][Alias("PSPath")][ValidateNotNullOrEmpty()][String]$LiteralPath,
        [Parameter(Mandatory=$false,HelpMessage="Also checks each parent folder of the item, up to the root.")][Switch]$Ancestors,
        [Parameter(Mandatory=$false,HelpMessage="Also checks everything under the item, if it is a folder that isn't itself a reparse point.")][Switch]$Recurse
    )
    # Check the platform once, before any input
    Begin {
        # Determine if the session isn't on Windows
        If ((Test-OZOFilesWindows) -eq $false) {
            # Not Windows; raise an error
            $PSCmdlet.ThrowTerminatingError((Get-OZOFilesPlatformError -Name $MyInvocation.MyCommand.Name))
        }
    }
    # Process each path from the parameter or the pipeline
    Process {
        # Try to check the item, its parents and everything under it; any failure stops the function
        Try {
            # Resolve the path against the PowerShell location
            [String] $fullPath = (Resolve-OZOFilesLiteralPath -LiteralPath $LiteralPath -ErrorAction Stop)
            # Get whether the item itself is a reparse point; this throws if it doesn't exist or can't be read
            [Boolean] $itemIsLink = (Test-OZOFilesReparsePoint -LiteralPath $fullPath -ErrorAction Stop)
            # Determine if the item is a reparse point; if so, return its path
            If ($itemIsLink -eq $true) { $fullPath }
            # Determine if Ancestors was specified
            If ($Ancestors -eq $true) {
                # Ancestors was specified; iterate over the parents from the text of the path, nearest first, until past the root
                [String] $parentPath = [System.IO.Path]::GetDirectoryName($fullPath)
                While ([String]::IsNullOrEmpty($parentPath) -eq $false) {
                    # Determine if the parent is a reparse point; if so, return its path without a trailing separator (a root keeps its own)
                    If ((Test-OZOFilesReparsePoint -LiteralPath $parentPath -ErrorAction Stop) -eq $true) { $(If ($parentPath.Length -gt [System.IO.Path]::GetPathRoot($parentPath).Length) { $parentPath.TrimEnd([System.IO.Path]::DirectorySeparatorChar) } Else { $parentPath }) }
                    # Go up one folder
                    $parentPath = [System.IO.Path]::GetDirectoryName($parentPath)
                }
            }
            # Determine if Recurse was specified and the item is a folder that isn't a reparse point; a link is never entered
            If ($Recurse -eq $true -and $itemIsLink -eq $false -and ([System.IO.File]::GetAttributes($fullPath) -band [System.IO.FileAttributes]::Directory) -ne 0) {
                # Search everything under the folder, returning each reparse point as it is found
                Find-OZOFilesChildReparsePoint -LiteralPath $fullPath -ErrorAction Stop
            }
        } Catch {
            # Failure; an entry can't be read, so raise the original error rather than report no links
            $PSCmdlet.ThrowTerminatingError((Get-OZOFilesUnwrappedError -ErrorRecord $_ -TargetObject $LiteralPath))
        }
    }
}

# New-OZOAdminOnlyDirectorySecurity function
Function New-OZOAdminOnlyDirectorySecurity {
    <#
        .SYNOPSIS
        Creates an access control list for a folder that only Administrators and SYSTEM can use.
        .DESCRIPTION
        The New-OZOAdminOnlyDirectorySecurity function returns a new DirectorySecurity object, in memory only, that is owned by Administrators (S-1-5-32-544), blocks inheritance from the parent folder without copying the inherited entries, and gives Administrators and SYSTEM (S-1-5-18) full control of the folder, its subfolders and files. Apply it with New-OZODirectoryWithSecurity when you create a folder, or with Set-Acl. Applying it needs an elevated session, because only an administrator can make Administrators the owner. The function runs only on Windows.
        .EXAMPLE
        New-OZODirectoryWithSecurity -LiteralPath "C:\Builds\Staging" -Security (New-OZOAdminOnlyDirectorySecurity)
        This command, run elevated, creates the Staging folder so that only Administrators and SYSTEM can use it from the moment it exists.
        .EXAMPLE
        Set-Acl -LiteralPath "C:\Builds\Staging" -AclObject (New-OZOAdminOnlyDirectorySecurity)
        This command, run elevated, replaces the permissions and owner of an existing folder.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.Security.AccessControl.DirectorySecurity. This function returns the access control list.
        .LINK
        https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/blob/main/Documentation/New-OZOAdminOnlyDirectorySecurity.md
        .NOTES
        Applied with Set-Acl to a folder that already exists, the new list doesn't remove any explicit entries from the files and folders already inside it.
    #>

    # Parameters
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Creates an object in memory only; it changes nothing on the system.')]
    [CmdletBinding()]
    [OutputType([System.Security.AccessControl.DirectorySecurity])]
    Param()
    # Determine if the session isn't on Windows
    If ((Test-OZOFilesWindows) -eq $false) {
        # Not Windows; raise an error
        $PSCmdlet.ThrowTerminatingError((Get-OZOFilesPlatformError -Name $MyInvocation.MyCommand.Name))
    }
    # Build a protected access control list owned by Administrators
    [System.Security.AccessControl.DirectorySecurity] $adminOnlySecurity = [System.Security.AccessControl.DirectorySecurity]::new()
    $adminOnlySecurity.SetOwner([System.Security.Principal.SecurityIdentifier]::new("S-1-5-32-544"))
    $adminOnlySecurity.SetAccessRuleProtection($true,$false)
    # Iterate over Administrators and SYSTEM; give each full control of the folder, its subfolders and files
    ForEach ($adminSid in @("S-1-5-32-544","S-1-5-18")) {
        $adminOnlySecurity.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new([System.Security.Principal.SecurityIdentifier]::new($adminSid),[System.Security.AccessControl.FileSystemRights]::FullControl,[System.Security.AccessControl.InheritanceFlags]"ContainerInherit, ObjectInherit",[System.Security.AccessControl.PropagationFlags]::None,[System.Security.AccessControl.AccessControlType]::Allow))
    }
    # Return the access control list
    return $adminOnlySecurity
}

# New-OZODirectoryWithSecurity function
Function New-OZODirectoryWithSecurity {
    <#
        .SYNOPSIS
        Creates a new folder with an access control list applied as it is created.
        .DESCRIPTION
        The New-OZODirectoryWithSecurity function creates a folder that must not exist yet, with Security applied by Windows as the folder is created, so that the folder is never open to other accounts, even for a moment. The parent folder must exist; if it doesn't, the function raises a DirectoryNotFoundException and changes nothing, unless you use CreateParents. If anything (a file, folder or link, even one whose target is gone) already exists at the path, the function raises an IOException and changes nothing, because Windows would return an existing folder without applying Security. If the nearest existing parent folder, or any folder above it, is a junction, symbolic link or other reparse point, the function raises an UnauthorizedAccessException and changes nothing. If the nearest existing parent folder is owned by an account other than Administrators (S-1-5-32-544), SYSTEM (S-1-5-18), TrustedInstaller (which owns C:\, C:\Windows and C:\Program Files) or the account running the function, or its owner can't be read, the function writes a warning naming the folder, its owner and what to do, and still creates the folder. After creating the folder, the function reads its access control list back and checks that it has exactly the explicit entries of Security, is protected from inheritance when Security is, and has the owner that Security names; when Security names no owner, the owner must be Administrators, SYSTEM or the account running the function. If not, another account created or changed the folder in the moment between the check and the creation, and the function raises an UnauthorizedAccessException. It then checks the folder and all its parents for reparse points again, and raises an UnauthorizedAccessException if one appeared. The function returns the new folder. The function runs only on Windows.
        .PARAMETER LiteralPath
        Specifies the path of the folder to create. A relative path is resolved against the current PowerShell location, and characters such as [ and ] are taken literally.
        .PARAMETER Security
        Specifies the access control list for the folder, such as the output of New-OZOAdminOnlyDirectorySecurity.
        .PARAMETER CreateParents
        Also creates any missing parent folders, one level at a time, each with Security and the same checks as the folder itself.
        .PARAMETER WhatIf
        Shows what would happen if the function runs. The function creates nothing and returns no output.
        .PARAMETER Confirm
        Prompts you for confirmation before creating the folder.
        .EXAMPLE
        New-OZODirectoryWithSecurity -LiteralPath "C:\Builds\Staging" -Security (New-OZOAdminOnlyDirectorySecurity)
        This command, run elevated, creates the Staging folder so that only Administrators and SYSTEM can use it, and returns the folder.
        .EXAMPLE
        New-OZODirectoryWithSecurity -LiteralPath "C:\Builds\Staging" -Security (New-OZOAdminOnlyDirectorySecurity) -WhatIf
        This command shows the folder it would create, and creates nothing.
        .INPUTS
        None. You can't pipe objects to this function.
        .OUTPUTS
        System.IO.DirectoryInfo. This function returns the new folder. It returns no output with WhatIf, or when you decline Confirm.
        .LINK
        https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/blob/main/Documentation/New-OZODirectoryWithSecurity.md
        .NOTES
        The checks can't make an existing parent folder safe: if an account other than Administrators and SYSTEM owns it or can delete what is in it (see Get-OZOAclWriter), that account can later move the new folder away and put its own in its place, so create folders only under parents that other accounts can't change. The function warns only about the owner of the nearest existing parent, not about the permissions of that folder or the owners of the folders above it. The account running the function is accepted as the owner because a folder that it owns is already under its control; when it runs elevated, programs that the same account runs without elevation can still change such a folder. With -WarningAction Stop, the warning stops the function before anything is created; pass it on the call itself, because $WarningPreference set in a script doesn't reach a module's functions. With WhatIf, the owner isn't read and no warning is written. When Security names Administrators as the owner, as the list from New-OZOAdminOnlyDirectorySecurity does, the session must be elevated; otherwise the folder isn't created and the function raises the error.
    #>

    # Parameters
    [CmdletBinding(SupportsShouldProcess = $true,ConfirmImpact = "Medium")]
    [OutputType([System.IO.DirectoryInfo])]
    Param(
        [Parameter(Mandatory=$true,HelpMessage="Specifies the path of the folder to create.")][ValidateNotNullOrEmpty()][String]$LiteralPath,
        [Parameter(Mandatory=$true,HelpMessage="Specifies the access control list for the folder.")][System.Security.AccessControl.DirectorySecurity]$Security,
        [Parameter(Mandatory=$false,HelpMessage="Also creates missing parent folders, each with the same access control list and the same checks.")][Switch]$CreateParents
    )
    # Determine if the session isn't on Windows
    If ((Test-OZOFilesWindows) -eq $false) {
        # Not Windows; raise an error
        $PSCmdlet.ThrowTerminatingError((Get-OZOFilesPlatformError -Name $MyInvocation.MyCommand.Name))
    }
    # Try to resolve the path against the PowerShell location
    Try {
        [String] $fullPath = (Resolve-OZOFilesLiteralPath -LiteralPath $LiteralPath -ErrorAction Stop)
        # Success
    } Catch {
        # Failure; the path isn't a file-system path, so raise the error
        $PSCmdlet.ThrowTerminatingError($_)
    }
    # Determine if ShouldProcess confirms creating the folder; it doesn't with -WhatIf, or when the caller declines -Confirm
    If ($PSCmdlet.ShouldProcess($fullPath,"Create the folder with the given access control list")) {
        # ShouldProcess confirms; try to create the folder and check it
        Try {
            # Determine if anything already exists at the path; Windows would return an existing folder without applying Security
            If ((Test-OZOFilesEntry -LiteralPath $fullPath -ErrorAction Stop) -eq $true) {
                # Something exists; raise an error and change nothing
                $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new([System.IO.IOException]::new("'" + $fullPath + "' already exists."),"OZOFilesDirectoryExists",[System.Management.Automation.ErrorCategory]::ResourceExists,$fullPath))
            }
            # Nothing exists; collect the missing parent folders, nearest first, stopping at the nearest parent that exists
            [System.Collections.Generic.List[String]] $createPaths = @()
            [String] $parentPath = [System.IO.Path]::GetDirectoryName($fullPath)
            While ([String]::IsNullOrEmpty($parentPath) -eq $false -and (Test-OZOFilesEntry -LiteralPath $parentPath -ErrorAction Stop) -eq $false) {
                $createPaths.Add($parentPath)
                $parentPath = [System.IO.Path]::GetDirectoryName($parentPath)
            }
            # Determine if no parent exists at all (a drive that doesn't exist), or a parent is missing and CreateParents wasn't specified
            If ([String]::IsNullOrEmpty($parentPath) -eq $true -or ($createPaths.Count -gt 0 -and $CreateParents -eq $false)) {
                # Parent is missing; raise an error and change nothing
                $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new([System.IO.DirectoryNotFoundException]::new("The parent folder of '" + $fullPath + "' doesn't exist; create it first, or use CreateParents."),"OZOFilesParentMissing",[System.Management.Automation.ErrorCategory]::ObjectNotFound,$fullPath))
            }
            # Get the first reparse point among the nearest existing parent and the folders above it
            [String] $linkPath = (Find-OZOFilesPathReparsePoint -LiteralPath $parentPath -ErrorAction Stop)
            # Determine if there is one; a folder created under a link could be redirected later
            If ([String]::IsNullOrEmpty($linkPath) -eq $false) {
                # Parent is a link; raise an error and change nothing
                $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new([System.UnauthorizedAccessException]::new("'" + $linkPath + "' is a junction, symbolic link or other reparse point, so '" + $fullPath + "' isn't created under it."),"OZOFilesParentIsLink",[System.Management.Automation.ErrorCategory]::SecurityError,$fullPath))
            }
            # Set an empty parent owner until it is read
            [String] $parentOwner = ""
            # Try to read the owner of the nearest existing parent; an owner can always change its permissions, so another owner could later move the new folder away and put its own in its place
            Try {
                $parentOwner = (Get-OZOFilesOwnerSid -LiteralPath $parentPath -ErrorAction Stop)
                # Success
            } Catch {
                # Failure; the owner can't be read, so warn that it isn't known whether the parent is safe; the folder is still created
                Write-Warning -Message ("The owner of '" + $parentPath + "' can't be read (" + $_.Exception.Message + "), so it isn't known whether another account could later move '" + $fullPath + "' away and put its own folder in its place. Check that Administrators, SYSTEM or TrustedInstaller owns '" + $parentPath + "', or make Administrators the owner.")
            }
            # Determine if the owner was read and is none of Administrators, SYSTEM, TrustedInstaller (which owns C:\, Windows and Program Files) and the account running the function
            If ([String]::IsNullOrEmpty($parentOwner) -eq $false -and @("S-1-5-32-544","S-1-5-18","S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464",[System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value) -notcontains $parentOwner) {
                # Another account owns the parent; get its name for the warning, or only its SID if it can't be translated
                [String] $ownerName = (Get-OZOFilesAccountName -Sid $parentOwner)
                # Determine if the SID translated to a name
                If ($ownerName -ne $parentOwner) {
                    # Name found; show the name and the SID
                    $ownerName = ($ownerName + " (" + $parentOwner + ")")
                }
                # Warn, naming the parent, its owner and what to do; the folder is still created
                Write-Warning -Message ("'" + $parentPath + "' is owned by " + $ownerName + ", not by Administrators, SYSTEM, TrustedInstaller or the account running this command, so that account could later move '" + $fullPath + "' away and put its own folder in its place. Create the folder under a parent that only administrators control, or make Administrators the owner of '" + $parentPath + "'.")
            }
            # Order the missing parents farthest first, then add the folder itself
            $createPaths.Reverse()
            $createPaths.Add($fullPath)
            # Iterate over the folders to create, one level at a time, so that each is checked before anything is created in it
            ForEach ($createPath in $createPaths) {
                # Determine if something appeared at this level since the check; Windows would return it without applying Security
                If ((Test-OZOFilesEntry -LiteralPath $createPath -ErrorAction Stop) -eq $true) {
                    # Something appeared; raise an error
                    $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new([System.IO.IOException]::new("'" + $createPath + "' already exists."),"OZOFilesDirectoryExists",[System.Management.Automation.ErrorCategory]::ResourceExists,$createPath))
                }
                # Create the folder with its access control list
                New-OZOFilesDirectoryWithAcl -LiteralPath $createPath -Security $Security -ErrorAction Stop
                # Determine if the folder doesn't have exactly the explicit entries, protection and owner of Security; then another account created or changed it first
                If ((Test-OZOFilesCreatedDirectory -LiteralPath $createPath -Security $Security -ErrorAction Stop) -eq $false) {
                    # Folder isn't the one this function created; raise an error
                    $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new([System.UnauthorizedAccessException]::new("'" + $createPath + "' was created or changed by another account while it was being created; its access control list doesn't match."),"OZOFilesDirectoryAclMismatch",[System.Management.Automation.ErrorCategory]::SecurityError,$createPath))
                }
            }
            # Get the first reparse point among the new folder and all its parents, now that they exist
            $linkPath = (Find-OZOFilesPathReparsePoint -LiteralPath $fullPath -ErrorAction Stop)
            # Determine if there is one; then the folder or a parent was replaced with a link while it was being created
            If ([String]::IsNullOrEmpty($linkPath) -eq $false) {
                # Folder or a parent is now a link; raise an error
                $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new([System.UnauthorizedAccessException]::new("'" + $linkPath + "' became a junction, symbolic link or other reparse point while '" + $fullPath + "' was being created."),"OZOFilesDirectoryLinked",[System.Management.Automation.ErrorCategory]::SecurityError,$fullPath))
            }
            # Folder is the one this function created; return it
            return (Get-Item -LiteralPath $fullPath -Force -ErrorAction Stop)
        } Catch {
            # Failure; raise the original error
            $PSCmdlet.ThrowTerminatingError((Get-OZOFilesUnwrappedError -ErrorRecord $_ -TargetObject $fullPath))
        }
    }
}

# Set-OZOBase64ToFile function
Function Set-OZOBase64ToFile {
    <#
        .SYNOPSIS
        Decodes a Base64 string and writes the bytes to a file.
        .DESCRIPTION
        The Set-OZOBase64ToFile function decodes a Base64 string and writes the bytes to a file, replacing the file if it exists. A relative path or a bare file name is resolved against the current PowerShell location, and PowerShell drive paths are accepted. The folder must already exist. The function returns True if the file was written, and False if it refuses the path (see Notes), the folder doesn't exist or isn't writable, or the write fails (for example, when another process has the file locked, or Path names a folder); a failed write also writes an error. With WhatIf, or when you decline Confirm, it neither checks the folder nor writes, and returns no output. If Base64 isn't a valid Base64 string, nothing is written and a MethodInvocationException error (wrapping a FormatException) is raised: inside a try block, or with -ErrorAction Stop, it stops the function and can be caught; otherwise, the function writes the error and returns False. Any file already at Path is left unchanged.
        .PARAMETER Base64
        Specifies the Base64 string to decode. You can pipe a string to this parameter.
        .PARAMETER Path
        Specifies the path of the file to write. An existing file is replaced. Characters such as [ and ] are taken literally (this parameter has never read wildcard characters).
        .PARAMETER LiteralPath
        Specifies the path of the file to write, exactly as Path does. It's provided so that every OZOFiles function that takes a path accepts LiteralPath. The aliases are PSPath and LP.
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
        System.Boolean. This function returns True if the file was written, and False if it refuses the path (see Notes), the folder doesn't exist or isn't writable, or the write fails. It returns no output with WhatIf, or when you decline Confirm.
        .LINK
        https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/blob/main/Documentation/Set-OZOBase64ToFile.md
        .NOTES
        To check that the folder is writable, the function creates a temporary file in it, which the system deletes as soon as it is closed; this updates the folder's last write time. Paths outside the file system (such as HKCU:\ or Variable:\), paths that aren't rooted, \\?\ and \\.\ device paths (with either slash, so //?/ and //./ too), paths that name an alternate data stream (such as file.txt:stream: any colon other than the drive letter's), paths whose file name is a reserved device name (CON, PRN, AUX, NUL, COM0 to COM9, LPT0 to LPT9, or COM or LPT followed by a superscript 1, 2 or 3, in upper or lower case and with or without an extension, such as nul.txt or "COM1 .log"), paths that can't be resolved (such as \??\C:\a, or x:ads when there's no X: drive; with an X: drive, x:ads is an ordinary file named ads in the current folder of X:, not a stream, and is written), and paths with no folder return False and write nothing. Don't run this function elevated against a folder that other users can write to: a link or junction placed there can redirect the write.
    #>

    # Parameters
    [CmdLetBinding(SupportsShouldProcess = $true,DefaultParameterSetName="Path")]
    [OutputType([Boolean])]
    Param(
        [Parameter(Mandatory=$true,Position=0,HelpMessage="Specifies the Base64 string to decode. You can pipe a string to this parameter.",ValueFromPipeline=$true)][String]$Base64,
        [Parameter(Mandatory=$true,Position=1,ParameterSetName="Path",HelpMessage="Specifies the path of the file to write. An existing file is replaced.")][String]$Path,
        [Parameter(Mandatory=$true,ParameterSetName="LiteralPath",HelpMessage="Specifies the path of the file to write, exactly as Path does.")][Alias("PSPath","LP")][String]$LiteralPath
    )
    # Process each string from the parameter or the pipeline
    Process {
        # Determine if LiteralPath was specified; if so, write to it (Path is read literally too)
        If ($PSCmdlet.ParameterSetName -eq "LiteralPath") { $Path = $LiteralPath }
        # Resolve Path against the PowerShell location, not the process's working directory, and get the provider it belongs to
        $fileProvider = $null
        $fileDrive    = $null
        [String] $fullPath = $Path
        Try {
            $fullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path,[ref]$fileProvider,[ref]$fileDrive)
        } Catch [System.Management.Automation.MethodInvocationException] {
            # Path can't be resolved (such as a drive that doesn't exist); leave the provider unset, so the path is refused below and nothing is written
            $fileProvider = $null
            Write-Verbose -Message ($Path + " can't be resolved: " + $_.Exception.InnerException.Message)
        }
        # Determine if ShouldProcess confirms writing the file; it doesn't with -WhatIf, or when the caller declines -Confirm
        If ($PSCmdlet.ShouldProcess($fullPath,"Write the decoded base-64 string")) {
            # ShouldProcess confirms; get the folder of a file-system path that is rooted, isn't a \\?\ or \\.\ device path, with either separator (.NET turns //?/ and //./ into device paths), and names no alternate data stream
            [String] $Directory = $null
            # Get the path after any drive letter and its colon, where a colon can only name an alternate data stream (file.txt:stream)
            [String] $afterDrive = $fullPath -replace '^[A-Za-z]:',''
            # Determine if Path is an ordinary file-system path
            If ($null -ne $fileProvider -and $fileProvider.Name -eq "FileSystem" -and $fullPath -notmatch '^[\\/]{2}[?.][\\/]' -and $afterDrive.Contains(":") -eq $false -and [System.IO.Path]::IsPathRooted($fullPath) -eq $true) {
                # Determine if the file name is a reserved device name such as NUL or COM1, which Windows can send to a device instead of a file
                If ((Test-OZOFilesReservedDeviceName -Path $fullPath) -eq $true) {
                    # File name is a reserved device name; write nothing and return False
                    Write-Verbose -Message ($Path + " names a reserved device (such as NUL or COM1), not a file.")
                    return $false
                }
                # Path is an ordinary file-system path; get its folder
                $Directory = [System.IO.Path]::GetDirectoryName($fullPath)
            }
            # Determine if there is no such folder (another provider such as the registry, a device path, an alternate data stream, or a root folder)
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

# Test-OZOAdminOnlyAcl function
Function Test-OZOAdminOnlyAcl {
    <#
        .SYNOPSIS
        Determines whether an access control list lets only Administrators and SYSTEM in.
        .DESCRIPTION
        The Test-OZOAdminOnlyAcl function returns True if the access control list blocks inheritance from the parent folder and every entry in it, explicit or inherited, Allow or Deny, is for Administrators (S-1-5-32-544) or SYSTEM (S-1-5-18); otherwise it returns False. By default it doesn't check the owner, whose implicit rights let it change the list; with RequireAdminOwner, it also returns False unless the owner is Administrators or SYSTEM. A protected list with no entries at all returns True. The function returns one Boolean for each list piped to it. The function runs only on Windows.
        .PARAMETER AclObject
        Specifies the access control list to check, such as the output of Get-Acl or New-OZOAdminOnlyDirectorySecurity. You can pipe access control lists to this parameter.
        .PARAMETER RequireAdminOwner
        Also requires the owner to be Administrators (S-1-5-32-544) or SYSTEM (S-1-5-18). A list that names no owner returns False.
        .EXAMPLE
        Get-Acl -LiteralPath "C:\Builds\Staging" | Test-OZOAdminOnlyAcl
        This command returns True if only Administrators and SYSTEM have entries in the Staging folder's permissions, and the folder doesn't inherit from its parent.
        .EXAMPLE
        Test-OZOAdminOnlyAcl -AclObject (New-OZOAdminOnlyDirectorySecurity)
        This command returns True.
        .EXAMPLE
        Get-Acl -LiteralPath "C:\Builds\Staging" | Test-OZOAdminOnlyAcl -RequireAdminOwner
        This command returns True only if, in addition, Administrators or SYSTEM owns the Staging folder, so that no other account can change its permissions.
        .INPUTS
        System.Security.AccessControl.FileSystemSecurity. You can pipe access control lists to this function.
        .OUTPUTS
        System.Boolean. This function returns True if only Administrators and SYSTEM have entries and inheritance is blocked, and otherwise False.
        .LINK
        https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/blob/main/Documentation/Test-OZOAdminOnlyAcl.md
    #>

    # Parameters
    [CmdletBinding()]
    [OutputType([Boolean])]
    Param(
        [Parameter(Mandatory=$true,ValueFromPipeline=$true,HelpMessage="Specifies the access control list to check.")][System.Security.AccessControl.FileSystemSecurity]$AclObject,
        [Parameter(Mandatory=$false,HelpMessage="Also requires the owner to be Administrators or SYSTEM.")][Switch]$RequireAdminOwner
    )
    # Check the platform once, before any input
    Begin {
        # Determine if the session isn't on Windows
        If ((Test-OZOFilesWindows) -eq $false) {
            # Not Windows; raise an error
            $PSCmdlet.ThrowTerminatingError((Get-OZOFilesPlatformError -Name $MyInvocation.MyCommand.Name))
        }
    }
    # Process each access control list from the parameter or the pipeline
    Process {
        # Control variable; True unless the list lets someone else in
        [Boolean] $isAdminOnly = $true
        # Determine if the list doesn't block inheritance
        If ($AclObject.AreAccessRulesProtected -eq $false) {
            # Inheritance isn't blocked; set False
            $isAdminOnly = $false
        # ElseIf determine if RequireAdminOwner was specified and the owner is missing or isn't Administrators or SYSTEM
        } ElseIf ($RequireAdminOwner -eq $true -and @("S-1-5-32-544","S-1-5-18") -notcontains [String]$AclObject.GetOwner([System.Security.Principal.SecurityIdentifier])) {
            # Owner isn't trusted, and its implicit rights let it change the list; set False
            $isAdminOnly = $false
        } Else {
            # Inheritance is blocked; iterate over the entries, read as SIDs so that no translation can fail
            ForEach ($accessRule in @($AclObject.GetAccessRules($true,$true,[System.Security.Principal.SecurityIdentifier]))) {
                # Determine if the entry is for an account other than Administrators or SYSTEM; if so, set False and stop
                If (@("S-1-5-32-544","S-1-5-18") -notcontains $accessRule.IdentityReference.Value) { $isAdminOnly = $false; break }
            }
        }
        # Return the result for this list
        $isAdminOnly
    }
}

# Test-OZOPath function
Function Test-OZOPath {
    <#
        .SYNOPSIS
        Determines whether a path exists and is readable, or is writable.
        .DESCRIPTION
        The Test-OZOPath function returns True if a path exists and is readable, and otherwise False. With the Writable parameter, it returns True if the path is writable instead. For a folder, readable means that its contents can be listed, even if it's empty or holds only hidden items; writable means that a temporary file could be created in it, which the system deletes as soon as it is closed. For a file, readable means that it can be opened for reading, and writable that it can be opened for writing (so a read-only file is readable but not writable); the function opens the file and closes it at once, without reading or writing anything. A file that another program holds open without sharing is neither readable nor writable. The function returns one Boolean for each path piped to it.
        .PARAMETER Path
        Specifies the path to test. Characters such as [ and ] are wildcard characters. You can pipe a path to this parameter.
        .PARAMETER LiteralPath
        Specifies the path to test. Characters such as [ and ] are taken literally. The aliases are PSPath and LP. You can't pipe objects to this parameter.
        .PARAMETER Writable
        Tests whether the path is writable, instead of whether it is readable.
        .PARAMETER WhatIf
        Has no effect on the result; it's kept so that scripts written for earlier versions keep working. With Writable, the function still creates its temporary file in a folder, because the file never replaces an existing one and the system deletes it as soon as it is closed.
        .PARAMETER Confirm
        Prompts you for confirmation before running the function. With Writable, it asks once before creating its temporary file, which the system deletes as soon as it is closed.
        .EXAMPLE
        Test-OZOPath -Path $env:TEMP -Writable
        This command returns True if a file can be created in the temporary folder.
        .EXAMPLE
        Test-OZOPath -Path "C:\NoSuchFolder"
        This command returns False, because the folder doesn't exist.
        .EXAMPLE
        Test-OZOPath -LiteralPath (Join-Path -Path $env:TEMP -ChildPath "Lab [1]") -Writable
        This command returns True if a file can be created in the folder named Lab [1] in the temporary folder.
        .INPUTS
        System.String. You can pipe a path to this function.
        .OUTPUTS
        System.Boolean. This function returns True if the path is readable (or, with Writable, writable), and otherwise False.
        .LINK
        https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/blob/main/Documentation/Test-OZOPath.md
        .NOTES
        Testing a folder with Writable creates a temporary file in it, which the system deletes as soon as it is closed; this updates the folder's last write time. Don't run it elevated against a folder that other users can write to: a link or junction placed there can redirect the file. Characters such as [ and ] in Path are treated as wildcard characters; use LiteralPath to take them literally, or escape them with [WildcardPattern]::Escape. With Path, a folder whose unescaped name contains them, such as Lab [1], isn't found, so it isn't readable, although Writable can still return True because the temporary file's path is taken literally. Objects piped to the function bind to Path. With Writable, a path outside the file system, such as Variable:\X[1] or HKCU:\X[1], returns False and creates nothing; before version 1.4.0, it could create the temporary file in the process's working directory and return True.
    #>

    # Parameters
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSShouldProcess', '', Justification = 'SupportsShouldProcess is kept so that callers passing -WhatIf or -Confirm, which version 1.1.0 accepted, keep working; the writability probe honours -Confirm through New-OZOFilesProbeFile, and runs under -WhatIf because it leaves nothing behind.')]
    [CmdLetBinding(SupportsShouldProcess = $true,DefaultParameterSetName="Path")]
    [OutputType([Boolean])]
    Param(
        [Parameter(Mandatory=$true,Position=0,ParameterSetName="Path",HelpMessage="Specifies the path to test. You can pipe a path to this parameter.",ValueFromPipeline=$true)][String]$Path,
        [Parameter(Mandatory=$false,HelpMessage="Tests whether the path is writable, instead of whether it is readable.")][Switch]$Writable,
        [Parameter(Mandatory=$true,ParameterSetName="LiteralPath",HelpMessage="Specifies the path to test, taken literally.")][Alias("PSPath","LP")][String]$LiteralPath
    )
    # Process each path from the parameter or the pipeline
    Process {
        # Determine if LiteralPath was specified; if so, read the path literally, and use it in messages
        [Boolean] $isLiteral = ($PSCmdlet.ParameterSetName -eq "LiteralPath")
        If ($isLiteral -eq $true) { $Path = $LiteralPath }
        # Control variables for readable and writable
        [Boolean] $isReadable = $false
        [Boolean] $isWritable = $false
        # Declare the item that holds the properties of the path
        [System.IO.FileSystemInfo] $Item = $null
        # Try to get the item
        Try {
            # Determine if LiteralPath was specified
            If ($isLiteral -eq $true) {
                # LiteralPath was specified; get the item, taking the path literally
                $Item = Get-Item -LiteralPath $LiteralPath -ErrorAction Stop
                # Determine if Get-Item found nothing; Windows PowerShell 5.1 returns nothing, with no error, for a missing literal path that has brackets
                If ($null -eq $Item) { throw ($LiteralPath + " does not exist.") }
            } Else {
                # Path was specified; get the item, reading wildcard characters
                $Item = Get-Item -Path $Path -ErrorAction Stop
            }
            # Success; determine if the path is a file, reading it as Get-Item did
            If (($isLiteral -eq $true -and (Test-Path -LiteralPath $LiteralPath -PathType Leaf -ErrorAction SilentlyContinue) -eq $true) -or ($isLiteral -eq $false -and (Test-Path -Path $Path -PathType Leaf -ErrorAction SilentlyContinue) -eq $true)) {
                # Path is a file; open it to test real access, without reading or writing anything, and letting other programs keep it open
                $isReadable = (Test-OZOFilesFileOpen -LiteralPath $Item.FullName -Access Read -Share ReadWrite)
                # Determine if Writable was specified; only then open the file for writing
                If ($Writable -eq $true) { $isWritable = (Test-OZOFilesFileOpen -LiteralPath $Item.FullName -Access Write -Share ReadWrite) }
            } Else {
                # Path is a folder; determine if Get-Item found it (it doesn't for "Lab [1]", whose brackets are wildcard characters)
                If ($null -ne $Item) {
                    # Folder was found; try to list it, so it is readable when its contents can be listed, even if it's empty
                    Try {
                        $null = Get-ChildItem -LiteralPath $Item.FullName -ErrorAction Stop
                        # Success; set readable
                        $isReadable = $true
                    } Catch {
                        # Failure; the folder can't be listed, so leave readable False
                        Write-Verbose -Message ($Path + " can't be listed: " + $_.Exception.Message)
                    }
                }
                # Determine if Writable was specified; only then write a probe file
                If ($Writable -eq $true) {
                    # Writable was specified; use the folder Get-Item resolved, so the path is never resolved twice and brackets stay literal
                    [String] $probeFolder = $null
                    # Determine if Get-Item found the folder
                    If ($null -ne $Item) {
                        # Folder was found; use its full path
                        $probeFolder = $Item.FullName
                    } Else {
                        # Folder was not found (Path has brackets, such as "Lab [1]"); resolve Path literally, as 1.1.0 did, and get the provider it belongs to
                        $probeProvider = $null
                        $probeDrive    = $null
                        $probeFolder   = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path,[ref]$probeProvider,[ref]$probeDrive)
                        # Determine if the path isn't a rooted file-system path (such as Variable:\X[1] or HKCU:\X[1]), which .NET would read relative to the process's working directory
                        If ($null -eq $probeProvider -or $probeProvider.Name -ne "FileSystem" -or [System.IO.Path]::IsPathRooted($probeFolder) -eq $false) {
                            # Path isn't a file-system path; return False without creating a probe file
                            Write-Verbose -Message ($Path + " isn't a file-system path.")
                            return $false
                        }
                    }
                    # Build a probe file path with a random name
                    [String] $TestPath = [System.IO.Path]::Combine($probeFolder,(New-Guid).Guid)
                    # Try to create the probe file; the system deletes it when it is closed, and it never touches an existing file, so -WhatIf doesn't skip it (it would change the answer)
                    Try {
                        $isWritable = (New-OZOFilesProbeFile -LiteralPath $TestPath -WhatIf:$false -ErrorAction Stop)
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

# Test-OZOZoneIdentifier function
Function Test-OZOZoneIdentifier {
    <#
        .SYNOPSIS
        Determines whether a file is marked as downloaded from the internet or another computer.
        .DESCRIPTION
        The Test-OZOZoneIdentifier function returns True if the file has a Zone.Identifier alternate data stream (the "Mark of the Web"), which web browsers and other programs add to a file that came from the internet or another computer, and otherwise False. It also returns False if the path doesn't exist or the file can't be read, so treat False as "no mark found", not as proof that the file was made on this computer. The function reads the stream's presence only, not its contents, and changes nothing. It returns one Boolean for each path piped to it. The function runs only on Windows.
        .PARAMETER LiteralPath
        Specifies the path of the file to check. Characters such as [ and ] are taken literally. You can pipe paths, or objects with a PSPath property such as the output of Get-ChildItem, to this parameter.
        .EXAMPLE
        Test-OZOZoneIdentifier -LiteralPath (Join-Path -Path $env:USERPROFILE -ChildPath "Downloads\example.iso")
        This command returns True if example.iso in the Downloads folder is marked as downloaded.
        .EXAMPLE
        Get-ChildItem -LiteralPath (Join-Path -Path $env:USERPROFILE -ChildPath "Downloads") -File | Where-Object { Test-OZOZoneIdentifier -LiteralPath $_.FullName }
        This command lists the files in the Downloads folder that are marked as downloaded.
        .INPUTS
        System.String. You can pipe a path to this function.
        .OUTPUTS
        System.Boolean. This function returns True if the file has a Zone.Identifier stream, and otherwise False.
        .LINK
        https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/blob/main/Documentation/Test-OZOZoneIdentifier.md
        .NOTES
        Unblock-File removes the mark. A file copied to a file system without alternate data streams, such as FAT32, loses it. The mark is a hint, not a security check: anyone who can change the file can remove it, so use the result for a warning, never to decide whether to trust a file. In Windows PowerShell 5.1, a missing path that contains [ or ], such as "missing [1].txt", returns False; before version 1.4.0, it returned True, as if the file were marked as downloaded.
    #>

    # Parameters
    [CmdletBinding()]
    [OutputType([Boolean])]
    Param(
        [Parameter(Mandatory=$true,ValueFromPipeline=$true,ValueFromPipelineByPropertyName=$true,HelpMessage="Specifies the path of the file to check.")][Alias("PSPath")][ValidateNotNullOrEmpty()][String]$LiteralPath
    )
    # Check the platform once, before any input
    Begin {
        # Determine if the session isn't on Windows
        If ((Test-OZOFilesWindows) -eq $false) {
            # Not Windows; raise an error
            $PSCmdlet.ThrowTerminatingError((Get-OZOFilesPlatformError -Name $MyInvocation.MyCommand.Name))
        }
    }
    # Process each path from the parameter or the pipeline
    Process {
        # Try to get the Zone.Identifier stream
        Try {
            $zoneStream = Get-Item -LiteralPath $LiteralPath -Stream "Zone.Identifier" -Force -ErrorAction Stop
            # Determine if Get-Item found nothing; Windows PowerShell 5.1 returns nothing, with no error, for a missing literal path that has brackets
            If ($null -eq $zoneStream) { throw ($LiteralPath + " does not exist.") }
            # Success; the file has the mark, so return True
            $true
        } Catch {
            # Failure; the file has no mark, doesn't exist or can't be read, so return False
            Write-Verbose -Message ($LiteralPath + " has no Zone.Identifier stream, or can't be read: " + $_.Exception.Message)
            $false
        }
    }
}

# Export the public functions
Export-ModuleMember -Function Get-OZOAclWriter,Get-OZOChildWriteTime,Get-OZODirectorySummary,Get-OZOFileIsLocked,Get-OZOFileToBase64,Get-OZOReparsePoint,New-OZOAdminOnlyDirectorySecurity,New-OZODirectoryWithSecurity,Set-OZOBase64ToFile,Test-OZOAdminOnlyAcl,Test-OZOPath,Test-OZOZoneIdentifier
