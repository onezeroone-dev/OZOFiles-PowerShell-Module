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
        It "returns True for an empty folder, and True with -Writable (Q2 fixed in 1.4.0; 1.3.0 returned False)" {
            $Folder = New-OZOTestFolder
            Test-OZOPath -Path $Folder.FullName | Should -BeTrue
            Test-OZOPath -Path $Folder.FullName -Writable | Should -BeTrue
        }
        It "returns True for a folder that holds only hidden items (it can be listed; 1.3.0 returned False)" {
            $Folder = New-OZOTestFolder
            $Hidden = Join-Path -Path $Folder.FullName -ChildPath "hidden.txt"
            Set-Content -LiteralPath $Hidden -Value "h"
            (Get-Item -LiteralPath $Hidden).Attributes = "Hidden"
            Test-OZOPath -Path $Folder.FullName | Should -BeTrue
        }
        It "returns False for a folder that can't be listed, but still probes it with -Writable" {
            $Folder = New-OZOTestFolder
            $Me = [System.Security.Principal.WindowsIdentity]::GetCurrent().User
            $Acl = Get-Acl -LiteralPath $Folder.FullName
            $Deny = [System.Security.AccessControl.FileSystemAccessRule]::new($Me, "ListDirectory", "Deny")
            $Acl.AddAccessRule($Deny)
            Set-Acl -LiteralPath $Folder.FullName -AclObject $Acl
            Try {
                Test-OZOPath -Path $Folder.FullName | Should -BeFalse
                Test-OZOPath -Path $Folder.FullName -Writable | Should -BeTrue
            } Finally {
                $Acl = Get-Acl -LiteralPath $Folder.FullName
                $null = $Acl.RemoveAccessRule($Deny)
                Set-Acl -LiteralPath $Folder.FullName -AclObject $Acl
            }
            @(Get-ChildItem -LiteralPath $Folder.FullName -Force).Count | Should -Be 0
        }
        It "returns True for -Writable under -WhatIf, and leaves nothing behind (Q3 fixed in 1.4.0; 1.3.0 skipped the probe and returned False)" {
            $Folder = New-OZOTestFolder
            Test-OZOPath -Path $Folder.FullName -Writable -WhatIf | Should -BeTrue
            Test-OZOPath -Path $Folder.FullName -Writable -WhatIf:$false | Should -BeTrue
            @(Get-ChildItem -LiteralPath $Folder.FullName -Force).Count | Should -Be 0
            Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesProbeFile -Times 2 -Exactly
        }
        It "returns False for -Writable with -WhatIf when files can't be created in the folder (Q3: the probe runs and fails)" {
            $Folder = New-OZOTestFolder
            $Me = [System.Security.Principal.WindowsIdentity]::GetCurrent().User
            $Acl = Get-Acl -LiteralPath $Folder.FullName
            $Deny = [System.Security.AccessControl.FileSystemAccessRule]::new($Me, "CreateFiles", "Deny")
            $Acl.AddAccessRule($Deny)
            Set-Acl -LiteralPath $Folder.FullName -AclObject $Acl
            Try {
                Test-OZOPath -Path $Folder.FullName -Writable -WhatIf | Should -BeFalse
            } Finally {
                $Acl = Get-Acl -LiteralPath $Folder.FullName
                $null = $Acl.RemoveAccessRule($Deny)
                Set-Acl -LiteralPath $Folder.FullName -AclObject $Acl
            }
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
    Context "Files (Q1 fixed in 1.4.0: the file is opened to test real access)" {
        It "returns True for a normal file, and True with -Writable (1.3.0 returned False with -Writable)" {
            $File = Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "normal.txt"
            Set-Content -LiteralPath $File -Value "x"
            Test-OZOPath -Path $File | Should -BeTrue
            Test-OZOPath -Path $File -Writable | Should -BeTrue
        }
        It "returns True for a read-only file, and False with -Writable (1.3.0 returned the opposite)" {
            $File = Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "readonly.txt"
            Set-Content -LiteralPath $File -Value "x"
            (Get-Item -LiteralPath $File).IsReadOnly = $true
            Test-OZOPath -Path $File | Should -BeTrue
            Test-OZOPath -Path $File -Writable | Should -BeFalse
        }
        It "returns True with -Writable under -WhatIf for a normal file (Q3)" {
            $File = Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "normal.txt"
            Set-Content -LiteralPath $File -Value "x"
            Test-OZOPath -Path $File -Writable -WhatIf | Should -BeTrue
        }
        It "returns False, and False with -Writable, for a file that the account can't read or write" {
            $File = Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "denied.txt"
            Set-Content -LiteralPath $File -Value "x"
            $Me = [System.Security.Principal.WindowsIdentity]::GetCurrent().User
            $Acl = Get-Acl -LiteralPath $File
            $Deny = [System.Security.AccessControl.FileSystemAccessRule]::new($Me, "ReadData, WriteData", "Deny")
            $Acl.AddAccessRule($Deny)
            Set-Acl -LiteralPath $File -AclObject $Acl
            Try {
                Test-OZOPath -Path $File | Should -BeFalse
                Test-OZOPath -Path $File -Writable | Should -BeFalse
            } Finally {
                $Acl = Get-Acl -LiteralPath $File
                $null = $Acl.RemoveAccessRule($Deny)
                Set-Acl -LiteralPath $File -AclObject $Acl
            }
        }
        It "returns False, and False with -Writable, for a file another program holds open with no sharing" {
            $File = Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "held.txt"
            Set-Content -LiteralPath $File -Value "x"
            $Stream = [System.IO.File]::Open($File, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
            Try {
                Test-OZOPath -Path $File | Should -BeFalse
                Test-OZOPath -Path $File -Writable | Should -BeFalse
            } Finally {
                $Stream.Dispose()
            }
        }
        It "returns True, and True with -Writable, for a file another program holds open with read and write sharing, with -Path and -LiteralPath (Contesta 1.4.0, mutants A02 and A03)" {
            $File = Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "shared [1].txt"
            Set-Content -LiteralPath $File -Value "x"
            $Stream = [System.IO.File]::Open($File, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::ReadWrite)
            Try {
                # -Path reads the brackets as wildcards, so escape them; -LiteralPath takes the name as it is
                $Escaped = [System.Management.Automation.WildcardPattern]::Escape($File)
                Test-OZOPath -Path $Escaped | Should -BeTrue
                Test-OZOPath -Path $Escaped -Writable | Should -BeTrue
                Test-OZOPath -LiteralPath $File | Should -BeTrue
                Test-OZOPath -LiteralPath $File -Writable | Should -BeTrue
            } Finally {
                $Stream.Dispose()
            }
        }
        It "doesn't change a file it tests, with or without -Writable, and creates nothing beside it" {
            $Folder = New-OZOTestFolder
            $File = Join-Path -Path $Folder.FullName -ChildPath "keep.bin"
            [System.IO.File]::WriteAllBytes($File, [Byte[]]@(4, 2))
            $Item = Get-Item -LiteralPath $File
            $Item.LastWriteTimeUtc = [DateTime]::new(2019, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)
            Test-OZOPath -Path $File | Should -BeTrue
            Test-OZOPath -Path $File -Writable | Should -BeTrue
            [System.IO.File]::ReadAllBytes($File) | Should -Be ([Byte[]]@(4, 2))
            (Get-Item -LiteralPath $File).LastWriteTimeUtc | Should -Be ([DateTime]::new(2019, 1, 1, 0, 0, 0, [DateTimeKind]::Utc))
            @(Get-ChildItem -LiteralPath $Folder.FullName -Force).Count | Should -Be 1
            Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesProbeFile -Times 0 -Exactly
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
    It "leaves nothing behind without calling Remove-Item, even when Remove-Item would fail (the system deletes the probe when it is closed)" {
        $Folder = New-OZOTestFolder
        Mock -ModuleName OZOFiles -CommandName Remove-Item -MockWith { throw "Remove-Item failed (test)" }
        Test-OZOPath -Path $Folder.FullName -Writable | Should -BeTrue
        @(Get-ChildItem -LiteralPath $Folder.FullName -Force).Count | Should -Be 0
        Should -Invoke -ModuleName OZOFiles -CommandName Remove-Item -Times 0 -Exactly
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
    It "returns False with -Writable, and never probes, for '<Display>', a path outside the file system that Get-Item doesn't match (Contesta 1.4.0; before, the probe went to a relative path in the process's working directory)" -ForEach @(
        @{ Display = "Variable:\OZOTest[1]"; Path = "Variable:\OZOTest[1]" }
        @{ Display = "HKCU:\Software\OZOTest[1]"; Path = "HKCU:\Software\OZOTest[1]" }
    ) {
        # The .NET guard refuses a relative probe path, so the old code also returned False here; the probe count is what tells the two apart
        Test-OZOPath -Path $Path -Writable | Should -BeFalse
        Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesProbeFile -Times 0 -Exactly
    }
}

Describe "Test-OZOPath -LiteralPath (Q5, opt-in in 1.4.0)" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
    }
    It "reads an existing folder named 'Lab [1]' with content as readable and writable, and leaves nothing behind" {
        $Folder = New-Item -ItemType Directory -Path (Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "Lab [1]")
        Set-Content -LiteralPath (Join-Path -Path $Folder.FullName -ChildPath "a.txt") -Value "a"
        Test-OZOPath -LiteralPath $Folder.FullName | Should -BeTrue
        Test-OZOPath -LiteralPath $Folder.FullName -Writable | Should -BeTrue
        @(Get-ChildItem -LiteralPath $Folder.FullName -Force).Count | Should -Be 1
        Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesProbeFile -Times 1 -Exactly -ParameterFilter { ([String]$PesterBoundParameters.LiteralPath).StartsWith($Folder.FullName + "\") }
    }
    It "tests the file 'x[1].txt' itself, not 'x1.txt', which -Path matches" {
        $Parent = New-OZOTestFolder
        $Bracket = Join-Path -Path $Parent.FullName -ChildPath "x[1].txt"
        $Plain = Join-Path -Path $Parent.FullName -ChildPath "x1.txt"
        [System.IO.File]::WriteAllBytes($Bracket, [Byte[]]@(1))
        [System.IO.File]::WriteAllBytes($Plain, [Byte[]]@(1))
        (Get-Item -LiteralPath $Bracket).IsReadOnly = $true
        Test-OZOPath -LiteralPath $Bracket | Should -BeTrue
        Test-OZOPath -LiteralPath $Bracket -Writable | Should -BeFalse
        # -Path keeps its wildcard reading: "x[1].txt" matches x1.txt, which is writable
        Test-OZOPath -Path $Bracket -Writable | Should -BeTrue
    }
    It "returns False, and probes nothing, for a path that doesn't exist" {
        $Missing = Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "missing [1]"
        Test-OZOPath -LiteralPath $Missing | Should -BeFalse
        Test-OZOPath -LiteralPath $Missing -Writable | Should -BeFalse
        Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesProbeFile -Times 0 -Exactly
        Test-Path -LiteralPath $Missing | Should -BeFalse
    }
    It "keeps escape characters: a WildcardPattern.Escape'd path is a different, missing path" {
        $Folder = New-Item -ItemType Directory -Path (Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "Lab [1]")
        Test-OZOPath -LiteralPath ([System.Management.Automation.WildcardPattern]::Escape($Folder.FullName)) -Writable | Should -BeFalse
        @(Get-ChildItem -LiteralPath $Folder.FullName -Force).Count | Should -Be 0
    }
    It "accepts a TestDrive: (PSDrive) path, and a relative path from the current location" {
        $Parent = New-OZOTestFolder
        $Folder = New-Item -ItemType Directory -Path (Join-Path -Path $Parent.FullName -ChildPath "Lab [1]")
        Test-OZOPath -LiteralPath ("TestDrive:\" + $Parent.Name + "\Lab [1]") -Writable | Should -BeTrue
        Push-Location -LiteralPath $Parent.FullName
        Try {
            Test-OZOPath -LiteralPath "Lab [1]" | Should -BeTrue
        } Finally {
            Pop-Location
        }
        @(Get-ChildItem -LiteralPath $Folder.FullName -Force).Count | Should -Be 0
    }
    It "tests files as -Path does: opens them without changing them, and creates nothing beside them" {
        $Folder = New-OZOTestFolder
        $File = Join-Path -Path $Folder.FullName -ChildPath "keep [1].bin"
        [System.IO.File]::WriteAllBytes($File, [Byte[]]@(4, 2))
        Test-OZOPath -LiteralPath $File | Should -BeTrue
        Test-OZOPath -LiteralPath $File -Writable | Should -BeTrue
        [System.IO.File]::ReadAllBytes($File) | Should -Be ([Byte[]]@(4, 2))
        @(Get-ChildItem -LiteralPath $Folder.FullName -Force).Count | Should -Be 1
        Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesProbeFile -Times 0 -Exactly
    }
    It "binds the aliases -PSPath and -LP to LiteralPath" {
        $Folder = New-Item -ItemType Directory -Path (Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "Lab [1]")
        Set-Content -LiteralPath (Join-Path -Path $Folder.FullName -ChildPath "a.txt") -Value "a"
        Test-OZOPath -PSPath $Folder.FullName | Should -BeTrue
        Test-OZOPath -LP $Folder.FullName | Should -BeTrue
    }
}

Describe "Test-OZOPath -Path keeps its wildcard reading (Q5 default, D10)" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
    }
    It "reads a WildcardPattern.Escape'd 'Lab [1]' as readable and writable, as OZO-AD-Manage-Delegations calls it" {
        $Folder = New-Item -ItemType Directory -Path (Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "Lab [1]")
        Set-Content -LiteralPath (Join-Path -Path $Folder.FullName -ChildPath "a.txt") -Value "a"
        $Escaped = [System.Management.Automation.WildcardPattern]::Escape($Folder.FullName)
        Test-OZOPath -Path $Escaped | Should -BeTrue
        Test-OZOPath -Path $Escaped -Writable -WhatIf:$false -Confirm:$false | Should -BeTrue
        @(Get-ChildItem -LiteralPath $Folder.FullName -Force).Count | Should -Be 1
    }
    It "still binds a positional path, and piped Get-ChildItem output, to Path (a piped 'Lab [1]' with content isn't readable)" {
        $Parent = New-OZOTestFolder
        $Bracket = New-Item -ItemType Directory -Path (Join-Path -Path $Parent.FullName -ChildPath "Lab [1]")
        Set-Content -LiteralPath (Join-Path -Path $Bracket.FullName -ChildPath "a.txt") -Value "a"
        $Plain = New-Item -ItemType Directory -Path (Join-Path -Path $Parent.FullName -ChildPath "plain")
        Set-Content -LiteralPath (Join-Path -Path $Plain.FullName -ChildPath "a.txt") -Value "a"
        Test-OZOPath $Plain.FullName | Should -BeTrue
        # Windows PowerShell 5.1 passes a piped item's name, so run from its parent folder
        Push-Location -LiteralPath $Parent.FullName
        Try {
            $Results = @(Get-ChildItem -LiteralPath $Parent.FullName | Sort-Object -Property Name | Test-OZOPath)
        } Finally {
            Pop-Location
        }
        # "Lab [1]" sorts first; -LiteralPath would read it as readable
        $Results | Should -Be @($false, $true)
    }
}
