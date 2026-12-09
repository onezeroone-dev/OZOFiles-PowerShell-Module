BeforeAll {
    # Load the module under test
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Import-OZOFilesUnderTest.ps1")
}

Describe "Test-OZOPath" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
    }
    Context "Folders" {
        It "returns True for a folder that has children, and True with -Writable" {
            $Folder = New-OZOTestFolder
            Set-Content -LiteralPath (Join-Path -Path $Folder.FullName -ChildPath "a.txt") -Value "a"
            Test-OZOPath -Path $Folder.FullName | Should -BeTrue
            Test-OZOPath -Path $Folder.FullName -Writable | Should -BeTrue
        }
        It "accepts a TestDrive: (PSDrive) path" {
            $Folder = New-OZOTestFolder
            Set-Content -LiteralPath (Join-Path -Path $Folder.FullName -ChildPath "a.txt") -Value "a"
            Test-OZOPath -Path ("TestDrive:\" + $Folder.Name) -Writable | Should -BeTrue
        }
        It "leaves no probe file behind after -Writable" {
            $Folder = New-OZOTestFolder
            Test-OZOPath -Path $Folder.FullName -Writable | Should -BeTrue
            @(Get-ChildItem -LiteralPath $Folder.FullName -Force).Count | Should -Be 0
        }
        It "writes nothing without -Writable (the readability check doesn't probe)" {
            $Folder = New-OZOTestFolder
            Set-Content -LiteralPath (Join-Path -Path $Folder.FullName -ChildPath "a.txt") -Value "a"
            (Get-Item -LiteralPath $Folder.FullName).LastWriteTime = [DateTime]::new(2019, 1, 1)
            Test-OZOPath -Path $Folder.FullName | Should -BeTrue
            Should -Invoke -ModuleName OZOFiles -CommandName New-Item -Times 0 -Exactly
            (Get-Item -LiteralPath $Folder.FullName).LastWriteTime | Should -Be ([DateTime]::new(2019, 1, 1))
        }
        It "returns False for an empty folder (held: open question Q2, the help says readable)" {
            # Characterises 1.1.0 behaviour: readability is [Boolean](Get-ChildItem ...), so an empty folder reads as unreadable
            $Folder = New-OZOTestFolder
            Test-OZOPath -Path $Folder.FullName | Should -BeFalse
            Test-OZOPath -Path $Folder.FullName -Writable | Should -BeTrue
        }
        It "returns False for -Writable under -WhatIf, because the probe honours -WhatIf (held: open question Q3)" {
            $Folder = New-OZOTestFolder
            Test-OZOPath -Path $Folder.FullName -Writable -WhatIf | Should -BeFalse
            Test-OZOPath -Path $Folder.FullName -Writable -WhatIf:$false | Should -BeTrue
        }
    }
    Context "Missing paths" {
        It "returns False for a path that doesn't exist, with or without -Writable" {
            $Missing = Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "missing"
            Test-OZOPath -Path $Missing | Should -BeFalse
            Test-OZOPath -Path $Missing -Writable | Should -BeFalse
            Test-Path -LiteralPath $Missing | Should -BeFalse
        }
    }
    Context "Files (held: open question Q1)" {
        It "returns True for a normal file, and False with -Writable (1.1.0 behaviour; the help says True)" {
            $File = Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "normal.txt"
            Set-Content -LiteralPath $File -Value "x"
            Test-OZOPath -Path $File | Should -BeTrue
            Test-OZOPath -Path $File -Writable | Should -BeFalse
        }
        It "returns False for a read-only file, and True with -Writable (1.1.0 behaviour; the help says the opposite)" {
            $File = Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "readonly.txt"
            Set-Content -LiteralPath $File -Value "x"
            (Get-Item -LiteralPath $File).IsReadOnly = $true
            Test-OZOPath -Path $File | Should -BeFalse
            Test-OZOPath -Path $File -Writable | Should -BeTrue
        }
    }
    Context "Pipeline input" {
        It "returns one result for each piped path, in order" {
            $Folder = New-OZOTestFolder
            Set-Content -LiteralPath (Join-Path -Path $Folder.FullName -ChildPath "a.txt") -Value "a"
            $Missing = Join-Path -Path $Folder.FullName -ChildPath "missing"
            $Results = @($Folder.FullName, $Missing, $Folder.FullName | Test-OZOPath)
            $Results.Count | Should -Be 3
            $Results[0] | Should -BeTrue
            $Results[1] | Should -BeFalse
            $Results[2] | Should -BeTrue
        }
    }
}

Describe "Test-OZOPath writability probe (PaulBlart M1)" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
        $script:Me = [System.Security.Principal.WindowsIdentity]::GetCurrent().User
    }
    It "leaves nothing behind when removing the probe would fail" {
        $Folder = New-OZOTestFolder
        Mock -ModuleName OZOFiles -CommandName Remove-Item -MockWith { throw "Remove-Item failed (test)" }
        $null = Test-OZOPath -Path $Folder.FullName -Writable
        @(Get-ChildItem -LiteralPath $Folder.FullName -Force).Count | Should -Be 0
    }
    It "probes the folder it resolved, and leaves nothing in either folder, for 'a[1]' beside 'a1' (held Q5: 'a[1]' matches 'a1')" {
        $Parent = New-OZOTestFolder
        $Bracket = New-Item -ItemType Directory -Path (Join-Path -Path $Parent.FullName -ChildPath "a[1]")
        $Plain = New-Item -ItemType Directory -Path (Join-Path -Path $Parent.FullName -ChildPath "a1")
        Test-OZOPath -Path $Bracket.FullName -Writable | Should -BeTrue
        @(Get-ChildItem -LiteralPath $Bracket.FullName -Force).Count | Should -Be 0
        @(Get-ChildItem -LiteralPath $Plain.FullName -Force).Count | Should -Be 0
    }
    It "returns False, and leaves an existing file untouched, when the probe's name is taken" {
        $Folder = New-OZOTestFolder
        $Taken = Join-Path -Path $Folder.FullName -ChildPath "taken.txt"
        [System.IO.File]::WriteAllBytes($Taken, [Byte[]]@(4, 2))
        Mock -ModuleName OZOFiles -CommandName New-Guid -MockWith { [PSCustomObject]@{ Guid = "taken.txt" } }
        Test-OZOPath -Path $Folder.FullName -Writable | Should -BeFalse
        [System.IO.File]::ReadAllBytes($Taken) | Should -Be ([Byte[]]@(4, 2))
        @(Get-ChildItem -LiteralPath $Folder.FullName -Force).Count | Should -Be 1
    }
    It "creates the probe through the guarded private wrapper, with a literal path inside the folder" {
        $Folder = New-OZOTestFolder
        Test-OZOPath -Path $Folder.FullName -Writable | Should -BeTrue
        Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesProbeFile -Times 1 -Exactly -ParameterFilter { ([String]$PesterBoundParameters.LiteralPath).StartsWith($Folder.FullName + "\") }
    }
    It "returns True, and leaves nothing behind, in a drop-box folder where files can be created but not deleted (1.1.0 returned False and left its probe file)" {
        $Folder = New-OZOTestFolder
        $Acl = Get-Acl -LiteralPath $Folder.FullName
        # Deny Delete on new files, and DeleteSubdirectoriesAndFiles on the folder (which would otherwise allow the delete)
        $Deny = [System.Security.AccessControl.FileSystemAccessRule]::new($script:Me, "Delete", "ObjectInherit", "InheritOnly", "Deny")
        $DenyChild = [System.Security.AccessControl.FileSystemAccessRule]::new($script:Me, "DeleteSubdirectoriesAndFiles", "Deny")
        $Acl.AddAccessRule($Deny)
        $Acl.AddAccessRule($DenyChild)
        Set-Acl -LiteralPath $Folder.FullName -AclObject $Acl
        Try {
            Test-OZOPath -Path $Folder.FullName -Writable | Should -BeTrue
            @(Get-ChildItem -LiteralPath $Folder.FullName -Force).Count | Should -Be 0
        } Finally {
            $Acl = Get-Acl -LiteralPath $Folder.FullName
            $null = $Acl.RemoveAccessRule($Deny)
            $null = $Acl.RemoveAccessRule($DenyChild)
            Set-Acl -LiteralPath $Folder.FullName -AclObject $Acl
            # Remove anything a failed probe left, now that it can be deleted
            Get-ChildItem -LiteralPath $Folder.FullName -Force | ForEach-Object { $_.Attributes = "Normal"; [System.IO.File]::Delete($_.FullName) }
        }
    }
    It "returns False with -Writable for a folder where files can't be created" {
        $Folder = New-OZOTestFolder
        $Acl = Get-Acl -LiteralPath $Folder.FullName
        $Deny = [System.Security.AccessControl.FileSystemAccessRule]::new($script:Me, "CreateFiles", "Deny")
        $Acl.AddAccessRule($Deny)
        Set-Acl -LiteralPath $Folder.FullName -AclObject $Acl
        Try {
            Test-OZOPath -Path $Folder.FullName -Writable | Should -BeFalse
        } Finally {
            $Acl = Get-Acl -LiteralPath $Folder.FullName
            $null = $Acl.RemoveAccessRule($Deny)
            Set-Acl -LiteralPath $Folder.FullName -AclObject $Acl
        }
        @(Get-ChildItem -LiteralPath $Folder.FullName -Force).Count | Should -Be 0
    }
    It "says an existing folder named 'Lab [1]' with content isn't readable, but is writable (held Q5: Get-ChildItem treats the brackets as wildcards, Get-Item falls back to the literal folder)" {
        $Folder = New-Item -ItemType Directory -Path (Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "Lab [1]")
        Set-Content -LiteralPath (Join-Path -Path $Folder.FullName -ChildPath "a.txt") -Value "a"
        Test-OZOPath -Path $Folder.FullName | Should -BeFalse
        Test-OZOPath -Path $Folder.FullName -Writable | Should -BeTrue
        @(Get-ChildItem -LiteralPath $Folder.FullName -Force).Count | Should -Be 1
    }
}