BeforeAll {
    # Load the module under test
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Import-OZOFilesUnderTest.ps1")
    # Bytes that include a zero, a high byte and a line ending, and their Base-64 form
    $script:Bytes = [Byte[]]@(0, 1, 2, 13, 10, 65, 255, 128)
    $script:Base64 = [System.Convert]::ToBase64String($script:Bytes)
}

Describe "Get-OZOFileToBase64" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
        $script:Folder = New-OZOTestFolder
        $script:File = Join-Path -Path $script:Folder.FullName -ChildPath "data.bin"
        [System.IO.File]::WriteAllBytes($script:File, $script:Bytes)
    }
    It "returns the Base-64 string of a file given by its full path" {
        Get-OZOFileToBase64 -Path $script:File | Should -BeExactly $script:Base64
    }
    It "returns the Base-64 string of a file given by a TestDrive: (PSDrive) path" {
        Get-OZOFileToBase64 -Path ("TestDrive:\" + $script:Folder.Name + "\data.bin") | Should -BeExactly $script:Base64
    }
    It "returns the Base-64 string of a file given by a path relative to the current location" {
        Push-Location -LiteralPath $script:Folder.FullName
        Try {
            Get-OZOFileToBase64 -Path ".\data.bin" | Should -BeExactly $script:Base64
        } Finally {
            Pop-Location
        }
    }
    It "returns the Base-64 string of a read-only file" {
        (Get-Item -LiteralPath $script:File).IsReadOnly = $true
        Get-OZOFileToBase64 -Path $script:File | Should -BeExactly $script:Base64
    }
    It "returns an empty string for an empty file" {
        $Empty = Join-Path -Path $script:Folder.FullName -ChildPath "empty.bin"
        [System.IO.File]::WriteAllBytes($Empty, [Byte[]]@())
        Get-OZOFileToBase64 -Path $Empty | Should -BeExactly ""
    }
    It "returns 'File not found' for a path that doesn't exist" {
        Get-OZOFileToBase64 -Path (Join-Path -Path $script:Folder.FullName -ChildPath "missing.bin") | Should -BeExactly "File not found"
    }
    It "returns 'File not found' for a folder, empty or not, without an error" {
        $Empty = New-OZOTestFolder
        Get-OZOFileToBase64 -Path $Empty.FullName -ErrorVariable Errors1 | Should -BeExactly "File not found"
        Get-OZOFileToBase64 -Path $script:Folder.FullName -ErrorVariable Errors2 | Should -BeExactly "File not found"
        @($Errors1).Count + @($Errors2).Count | Should -Be 0
    }
    It "returns one result for each piped path, in order" {
        $Results = @($script:File, (Join-Path -Path $script:Folder.FullName -ChildPath "missing.bin"), $script:File | Get-OZOFileToBase64)
        $Results.Count | Should -Be 3
        $Results[0] | Should -BeExactly $script:Base64
        $Results[1] | Should -BeExactly "File not found"
        $Results[2] | Should -BeExactly $script:Base64
    }
    It "writes nothing (the -Writable probe isn't used)" {
        $null = Get-OZOFileToBase64 -Path $script:File
        Should -Invoke -ModuleName OZOFiles -CommandName New-Item -Times 0 -Exactly
    }
}

Describe "Set-OZOBase64ToFile" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
        $script:Folder = New-OZOTestFolder
    }
    It "writes the decoded bytes to a full path and returns True" {
        $Target = Join-Path -Path $script:Folder.FullName -ChildPath "out.bin"
        Set-OZOBase64ToFile -Base64 $script:Base64 -Path $Target | Should -BeTrue
        [System.IO.File]::ReadAllBytes($Target) | Should -Be $script:Bytes
    }
    It "round-trips with Get-OZOFileToBase64" {
        $Target = Join-Path -Path $script:Folder.FullName -ChildPath "out.bin"
        $null = Set-OZOBase64ToFile -Base64 $script:Base64 -Path $Target
        Get-OZOFileToBase64 -Path $Target | Should -BeExactly $script:Base64
    }
    It "overwrites an existing file" {
        $Target = Join-Path -Path $script:Folder.FullName -ChildPath "out.bin"
        Set-Content -LiteralPath $Target -Value "old content that is longer than the new bytes"
        Set-OZOBase64ToFile -Base64 $script:Base64 -Path $Target | Should -BeTrue
        [System.IO.File]::ReadAllBytes($Target) | Should -Be $script:Bytes
    }
    It "writes to a TestDrive: (PSDrive) path and returns True" {
        Set-OZOBase64ToFile -Base64 $script:Base64 -Path ("TestDrive:\" + $script:Folder.Name + "\drive.bin") | Should -BeTrue
        [System.IO.File]::ReadAllBytes((Join-Path -Path $script:Folder.FullName -ChildPath "drive.bin")) | Should -Be $script:Bytes
    }
    It "writes a bare file name to the current location and returns True" {
        Push-Location -LiteralPath $script:Folder.FullName
        Try {
            Set-OZOBase64ToFile -Base64 $script:Base64 -Path "bare.bin" | Should -BeTrue
        } Finally {
            Pop-Location
        }
        [System.IO.File]::ReadAllBytes((Join-Path -Path $script:Folder.FullName -ChildPath "bare.bin")) | Should -Be $script:Bytes
    }
    It "resolves a relative path against the PowerShell location, not the process's working directory" {
        # Both folders are inside TestDrive, so even the 1.1.0 behaviour (the process directory) writes nowhere else
        $ProcessDir = New-OZOTestFolder
        $null = New-Item -ItemType Directory -Path (Join-Path -Path $ProcessDir.FullName -ChildPath "rel")
        $null = New-Item -ItemType Directory -Path (Join-Path -Path $script:Folder.FullName -ChildPath "rel")
        $SavedProcessDir = [System.Environment]::CurrentDirectory
        Push-Location -LiteralPath $script:Folder.FullName
        Try {
            [System.Environment]::CurrentDirectory = $ProcessDir.FullName
            $null = Set-OZOBase64ToFile -Base64 $script:Base64 -Path "rel\relative.bin"
        } Finally {
            [System.Environment]::CurrentDirectory = $SavedProcessDir
            Pop-Location
        }
        Test-Path -LiteralPath (Join-Path -Path $script:Folder.FullName -ChildPath "rel\relative.bin") | Should -BeTrue
        Test-Path -LiteralPath (Join-Path -Path $ProcessDir.FullName -ChildPath "rel\relative.bin") | Should -BeFalse
    }
    It "returns False, and writes nothing, when the folder doesn't exist" {
        $Target = Join-Path -Path $script:Folder.FullName -ChildPath "missing\out.bin"
        $Result = @(Set-OZOBase64ToFile -Base64 $script:Base64 -Path $Target)
        $Result.Count | Should -Be 1
        $Result[0] | Should -BeFalse
        Test-Path -LiteralPath (Join-Path -Path $script:Folder.FullName -ChildPath "missing") | Should -BeFalse
    }
    It "writes nothing, and returns nothing, with -WhatIf" {
        $Target = Join-Path -Path $script:Folder.FullName -ChildPath "whatif.bin"
        @(Set-OZOBase64ToFile -Base64 $script:Base64 -Path $Target -WhatIf).Count | Should -Be 0
        @(Get-ChildItem -LiteralPath $script:Folder.FullName -Force).Count | Should -Be 0
    }
    It "doesn't run the writability probe or the write with -WhatIf (it asks ShouldProcess first)" {
        $Target = Join-Path -Path $script:Folder.FullName -ChildPath "whatif.bin"
        $null = Set-OZOBase64ToFile -Base64 $script:Base64 -Path $Target -WhatIf
        Should -Invoke -ModuleName OZOFiles -CommandName New-Item -Times 0 -Exactly
        $Body = (Get-Command -Name Set-OZOBase64ToFile).ScriptBlock.Ast
        @($Body.FindAll({ Param ($Node) $Node -is [System.Management.Automation.Language.InvokeMemberExpressionAst] -and $Node.Member.Value -eq "ShouldProcess" }, $true)).Count | Should -Be 1
    }
    It "writes with -Confirm:`$false" {
        $Target = Join-Path -Path $script:Folder.FullName -ChildPath "confirm.bin"
        Set-OZOBase64ToFile -Base64 $script:Base64 -Path $Target -Confirm:$false | Should -BeTrue
        [System.IO.File]::ReadAllBytes($Target) | Should -Be $script:Bytes
    }
    It "throws a FormatException for a string that isn't Base-64, and writes nothing (1.1.0 behaviour, kept)" {
        $Target = Join-Path -Path $script:Folder.FullName -ChildPath "bad.bin"
        # The .NET FormatException reaches the caller wrapped in a MethodInvocationException
        $Thrown = $null
        Try { $null = Set-OZOBase64ToFile -Base64 "not base-64!" -Path $Target } Catch { $Thrown = $_.Exception }
        $Thrown | Should -Not -BeNullOrEmpty
        $Thrown.GetBaseException() | Should -BeOfType [System.FormatException]
        Test-Path -LiteralPath $Target | Should -BeFalse
    }
    It "writes each piped string in turn and returns True for each; the last one wins" {
        $Target = Join-Path -Path $script:Folder.FullName -ChildPath "piped.bin"
        $Second = [System.Convert]::ToBase64String([Byte[]]@(9, 8, 7))
        $Results = @($script:Base64, $Second | Set-OZOBase64ToFile -Path $Target)
        $Results.Count | Should -Be 2
        $Results[0] | Should -BeTrue
        $Results[1] | Should -BeTrue
        [System.IO.File]::ReadAllBytes($Target) | Should -Be ([Byte[]]@(9, 8, 7))
    }
}

Describe "Set-OZOBase64ToFile when the write fails" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
        $script:Folder = New-OZOTestFolder
        $script:Existing = Join-Path -Path $script:Folder.FullName -ChildPath "existing.bin"
        [System.IO.File]::WriteAllBytes($script:Existing, [Byte[]]@(7, 7, 7))
    }
    It "returns False, with one error, when an existing file is locked by another process" {
        $Stream = [System.IO.File]::Open($script:Existing, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
        Try {
            $Result = Invoke-OZOOutsideTry -ScriptBlock { Param ($B, $P) Set-OZOBase64ToFile -Base64 $B -Path $P } -ArgumentList $script:Base64, $script:Existing
        } Finally {
            $Stream.Dispose()
        }
        @($Result.Output) | Should -Be @($false)
        $Result.Errors.Count | Should -Be 1
        [System.IO.File]::ReadAllBytes($script:Existing) | Should -Be ([Byte[]]@(7, 7, 7))
    }
    It "returns False, with one error, when Path names an existing folder" {
        $Target = New-Item -ItemType Directory -Path (Join-Path -Path $script:Folder.FullName -ChildPath "afolder")
        $Result = Invoke-OZOOutsideTry -ScriptBlock { Param ($B, $P) Set-OZOBase64ToFile -Base64 $B -Path $P } -ArgumentList $script:Base64, $Target.FullName
        @($Result.Output) | Should -Be @($false)
        $Result.Errors.Count | Should -Be 1
        Test-Path -LiteralPath $Target.FullName -PathType Container | Should -BeTrue
    }
    It "returns False, with one error, and leaves an existing file unchanged, for a string that isn't Base-64 (Q7)" {
        $Result = Invoke-OZOOutsideTry -ScriptBlock { Param ($P) Set-OZOBase64ToFile -Base64 "not base-64!" -Path $P } -ArgumentList $script:Existing
        @($Result.Output) | Should -Be @($false)
        $Result.Errors.Count | Should -Be 1
        $Result.Errors[0].Exception.GetBaseException() | Should -BeOfType [System.FormatException]
        [System.IO.File]::ReadAllBytes($script:Existing) | Should -Be ([Byte[]]@(7, 7, 7))
    }
    It "still stops with -ErrorAction Stop, and inside a caller's try, for a string that isn't Base-64 (Q7)" {
        $Result = Invoke-OZOOutsideTry -ScriptBlock { Param ($P) Try { Set-OZOBase64ToFile -Base64 "not base-64!" -Path $P -ErrorAction Stop; "not stopped" } Catch { "stopped" } } -ArgumentList $script:Existing
        @($Result.Output) | Should -Be @("stopped")
        $Thrown = $null
        Try { $null = Set-OZOBase64ToFile -Base64 "not base-64!" -Path $script:Existing } Catch { $Thrown = $_.Exception }
        $Thrown.GetBaseException() | Should -BeOfType [System.FormatException]
    }
    It "still returns True, with no error, when the write succeeds over an existing file outside a try" {
        $Result = Invoke-OZOOutsideTry -ScriptBlock { Param ($B, $P) Set-OZOBase64ToFile -Base64 $B -Path $P } -ArgumentList $script:Base64, $script:Existing
        @($Result.Output) | Should -Be @($true)
        $Result.Errors.Count | Should -Be 0
        [System.IO.File]::ReadAllBytes($script:Existing) | Should -Be $script:Bytes
    }
    It "keeps the guard on the byte write in the nested pipeline" {
        $null = Invoke-OZOOutsideTry -ScriptBlock { Param ($B, $P) Set-OZOBase64ToFile -Base64 $B -Path $P } -ArgumentList $script:Base64, $script:Existing
        Should -Invoke -ModuleName OZOFiles -CommandName Write-OZOFilesByteArray -Times 1 -Exactly
    }
}