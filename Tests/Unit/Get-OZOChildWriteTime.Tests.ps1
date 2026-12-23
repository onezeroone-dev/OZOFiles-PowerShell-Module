BeforeAll {
    # Load the module under test
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Import-OZOFilesUnderTest.ps1")
    $script:Epoch = Get-Date -Year 1970 -Month 1 -Day 1 -Hour 0 -Minute 0 -Second 0

    Function New-OZOTestTree {
        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper that creates files only under the TestDrive: drive, which Pester removes after the run.')]
        [CmdletBinding()]
        Param ()
        # Creates a folder with a file, a subfolder and a nested file, each with a known write time, and returns the folder
        $Folder = New-OZOTestFolder
        $Sub = New-Item -ItemType Directory -Path (Join-Path -Path $Folder.FullName -ChildPath "sub")
        $A = New-Item -ItemType File -Path (Join-Path -Path $Folder.FullName -ChildPath "a.txt")
        $B = New-Item -ItemType File -Path (Join-Path -Path $Sub.FullName -ChildPath "b.txt")
        $A.LastWriteTime = [DateTime]::new(2020, 1, 2, 3, 4, 5)
        $B.LastWriteTime = [DateTime]::new(2024, 6, 7, 8, 9, 10)
        (Get-Item -LiteralPath $Sub.FullName).LastWriteTime = [DateTime]::new(2022, 1, 1, 0, 0, 0)
        return $Folder
    }
}

Describe "Get-OZOChildWriteTime" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
    }
    It "returns the newest write time among all children, recursively" {
        $Folder = New-OZOTestTree
        Get-OZOChildWriteTime -Path $Folder.FullName | Should -Be ([DateTime]::new(2024, 6, 7, 8, 9, 10))
    }
    It "returns the oldest write time with -Oldest" {
        $Folder = New-OZOTestTree
        Get-OZOChildWriteTime -Path $Folder.FullName -Oldest | Should -Be ([DateTime]::new(2020, 1, 2, 3, 4, 5))
    }
    It "returns a DateTime" {
        $Folder = New-OZOTestTree
        Get-OZOChildWriteTime -Path $Folder.FullName | Should -BeOfType [DateTime]
    }
    It "inspects the current location when Path isn't given" {
        $Folder = New-OZOTestTree
        Push-Location -LiteralPath $Folder.FullName
        Try {
            Get-OZOChildWriteTime | Should -Be ([DateTime]::new(2024, 6, 7, 8, 9, 10))
        } Finally {
            Pop-Location
        }
    }
    It "returns 1970-01-01 00:00:00 for a path that doesn't exist, with or without -Oldest" {
        $Missing = Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "missing"
        (Get-OZOChildWriteTime -Path $Missing).ToString("s") | Should -Be $script:Epoch.ToString("s")
        (Get-OZOChildWriteTime -Path $Missing -Oldest).ToString("s") | Should -Be $script:Epoch.ToString("s")
    }
    It "returns 1970-01-01 00:00:00 for an empty folder, with or without -Oldest (1.1.0 behaviour, kept)" {
        $Folder = New-OZOTestFolder
        (Get-OZOChildWriteTime -Path $Folder.FullName).ToString("s") | Should -Be $script:Epoch.ToString("s")
        (Get-OZOChildWriteTime -Path $Folder.FullName -Oldest).ToString("s") | Should -Be $script:Epoch.ToString("s")
    }
    It "returns 1970-01-01 00:00:00 for a folder that holds only a hidden file, with or without -Oldest (kept in 1.4.0, when Test-OZOPath began calling such a folder readable)" {
        $Folder = New-OZOTestFolder
        $Hidden = New-Item -ItemType File -Path (Join-Path -Path $Folder.FullName -ChildPath "hidden.txt")
        $Hidden.LastWriteTime = [DateTime]::new(2025, 1, 1)
        $Hidden.Attributes = "Hidden"
        (Get-OZOChildWriteTime -Path $Folder.FullName).ToString("s") | Should -Be $script:Epoch.ToString("s")
        (Get-OZOChildWriteTime -Path $Folder.FullName -Oldest).ToString("s") | Should -Be $script:Epoch.ToString("s")
    }
    It "returns the write time of a read-only file given as Path (1.4.0: the file is readable; 1.3.0 returned 1970-01-01)" {
        $File = New-Item -ItemType File -Path (Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "readonly.txt")
        $File.LastWriteTime = [DateTime]::new(2023, 3, 4, 5, 6, 7)
        $File.IsReadOnly = $true
        Get-OZOChildWriteTime -Path $File.FullName | Should -Be ([DateTime]::new(2023, 3, 4, 5, 6, 7))
    }
    It "writes nothing to the folder it inspects (the -Writable probe isn't used)" {
        $Folder = New-OZOTestTree
        $null = Get-OZOChildWriteTime -Path $Folder.FullName
        Should -Invoke -ModuleName OZOFiles -CommandName New-Item -Times 0 -Exactly
    }
}

Describe "Get-OZOChildWriteTime held behaviour (Contesta F4, F5)" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
    }
    It "returns 1970-01-01 for an existing folder named 'Lab [1]' (held Q5)" {
        $Folder = New-Item -ItemType Directory -Path (Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "Lab [1]")
        $File = New-Item -ItemType File -Path (Join-Path -Path $Folder.FullName -ChildPath "a.txt")
        $File.LastWriteTime = [DateTime]::new(2020, 1, 1)
        (Get-OZOChildWriteTime -Path $Folder.FullName).ToString("s") | Should -Be $script:Epoch.ToString("s")
    }
    It "ignores a hidden file, even the newest, but counts a system file (held Q6)" {
        $Folder = New-OZOTestTree
        $Hidden = New-Item -ItemType File -Path (Join-Path -Path $Folder.FullName -ChildPath "hidden.txt")
        $Hidden.LastWriteTime = [DateTime]::new(2025, 1, 1)
        $Hidden.Attributes = "Hidden"
        Get-OZOChildWriteTime -Path $Folder.FullName | Should -Be ([DateTime]::new(2024, 6, 7, 8, 9, 10))
        $System = New-Item -ItemType File -Path (Join-Path -Path $Folder.FullName -ChildPath "system.txt")
        $System.LastWriteTime = [DateTime]::new(2026, 1, 1)
        $System.Attributes = "System"
        Get-OZOChildWriteTime -Path $Folder.FullName | Should -Be ([DateTime]::new(2026, 1, 1))
    }
}

Describe "Get-OZOChildWriteTime -LiteralPath and -Force (Q5, Q6, opt-in in 1.4.0)" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
    }
    It "inspects an existing folder named 'Lab [1]' with -LiteralPath, and with its aliases -PSPath and -LP" {
        $Folder = New-Item -ItemType Directory -Path (Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "Lab [1]")
        $File = New-Item -ItemType File -Path (Join-Path -Path $Folder.FullName -ChildPath "a [2].txt")
        $File.LastWriteTime = [DateTime]::new(2020, 1, 1)
        Get-OZOChildWriteTime -LiteralPath $Folder.FullName | Should -Be ([DateTime]::new(2020, 1, 1))
        Get-OZOChildWriteTime -LiteralPath $Folder.FullName -Oldest | Should -Be ([DateTime]::new(2020, 1, 1))
        Get-OZOChildWriteTime -PSPath $Folder.FullName | Should -Be ([DateTime]::new(2020, 1, 1))
        Get-OZOChildWriteTime -LP $Folder.FullName | Should -Be ([DateTime]::new(2020, 1, 1))
    }
    It "returns 1970-01-01 00:00:00 for a -LiteralPath that doesn't exist, including an escaped one" {
        $Folder = New-Item -ItemType Directory -Path (Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "Lab [1]")
        $null = New-Item -ItemType File -Path (Join-Path -Path $Folder.FullName -ChildPath "a.txt")
        (Get-OZOChildWriteTime -LiteralPath (Join-Path -Path $Folder.FullName -ChildPath "missing")).ToString("s") | Should -Be $script:Epoch.ToString("s")
        (Get-OZOChildWriteTime -LiteralPath ([System.Management.Automation.WildcardPattern]::Escape($Folder.FullName))).ToString("s") | Should -Be $script:Epoch.ToString("s")
    }
    It "still reads -Path as wildcards: an escaped 'Lab [1]' is inspected, and a positional path binds to Path" {
        $Folder = New-Item -ItemType Directory -Path (Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "Lab [1]")
        $File = New-Item -ItemType File -Path (Join-Path -Path $Folder.FullName -ChildPath "a.txt")
        $File.LastWriteTime = [DateTime]::new(2020, 1, 1)
        Get-OZOChildWriteTime -Path ([System.Management.Automation.WildcardPattern]::Escape($Folder.FullName)) | Should -Be ([DateTime]::new(2020, 1, 1))
        Get-OZOChildWriteTime ([System.Management.Automation.WildcardPattern]::Escape($Folder.FullName)) | Should -Be ([DateTime]::new(2020, 1, 1))
    }
    It "includes a hidden file, newest or oldest, with -Force" {
        $Folder = New-OZOTestTree
        $Hidden = New-Item -ItemType File -Path (Join-Path -Path $Folder.FullName -ChildPath "hidden.txt")
        $Hidden.LastWriteTime = [DateTime]::new(2025, 1, 1)
        $Hidden.Attributes = "Hidden"
        $Old = New-Item -ItemType File -Path (Join-Path -Path $Folder.FullName -ChildPath "old.txt")
        $Old.LastWriteTime = [DateTime]::new(2001, 1, 1)
        $Old.Attributes = "Hidden"
        Get-OZOChildWriteTime -Path $Folder.FullName -Force | Should -Be ([DateTime]::new(2025, 1, 1))
        Get-OZOChildWriteTime -Path $Folder.FullName -Force -Oldest | Should -Be ([DateTime]::new(2001, 1, 1))
        Get-OZOChildWriteTime -LiteralPath $Folder.FullName -Force | Should -Be ([DateTime]::new(2025, 1, 1))
        # Default unchanged: both hidden files are skipped
        Get-OZOChildWriteTime -Path $Folder.FullName | Should -Be ([DateTime]::new(2024, 6, 7, 8, 9, 10))
        Get-OZOChildWriteTime -Path $Folder.FullName -Oldest | Should -Be ([DateTime]::new(2020, 1, 2, 3, 4, 5))
        Get-OZOChildWriteTime -LiteralPath $Folder.FullName | Should -Be ([DateTime]::new(2024, 6, 7, 8, 9, 10))
    }
    It "enters a hidden subfolder with -Force, and returns a folder's only hidden file's time" {
        $Folder = New-OZOTestFolder
        $Sub = New-Item -ItemType Directory -Path (Join-Path -Path $Folder.FullName -ChildPath "hiddensub")
        $Inner = New-Item -ItemType File -Path (Join-Path -Path $Sub.FullName -ChildPath "inner.txt")
        $Inner.LastWriteTime = [DateTime]::new(2023, 3, 3)
        $Sub.LastWriteTime = [DateTime]::new(2010, 1, 1)
        $Sub.Attributes = "Hidden, Directory"
        Get-OZOChildWriteTime -Path $Folder.FullName -Force | Should -Be ([DateTime]::new(2023, 3, 3))
        Get-OZOChildWriteTime -Path $Folder.FullName -Force -Oldest | Should -Be ([DateTime]::new(2010, 1, 1))
        (Get-OZOChildWriteTime -Path $Folder.FullName).ToString("s") | Should -Be $script:Epoch.ToString("s")
    }
    It "returns 1970-01-01 00:00:00 for a hidden folder given as the path without -Force (unchanged in 1.4.0)" {
        $Folder = New-OZOTestTree
        (Get-Item -LiteralPath $Folder.FullName).Attributes = "Hidden, Directory"
        (Get-OZOChildWriteTime -Path $Folder.FullName).ToString("s") | Should -Be $script:Epoch.ToString("s")
        (Get-OZOChildWriteTime -Path $Folder.FullName -Oldest).ToString("s") | Should -Be $script:Epoch.ToString("s")
        (Get-OZOChildWriteTime -LiteralPath $Folder.FullName).ToString("s") | Should -Be $script:Epoch.ToString("s")
    }
    It "inspects a hidden folder given as the path with -Force, as Get-Item -Force finds it (D10)" {
        $Folder = New-OZOTestTree
        (Get-Item -LiteralPath $Folder.FullName).Attributes = "Hidden, Directory"
        Get-OZOChildWriteTime -Path $Folder.FullName -Force | Should -Be ([DateTime]::new(2024, 6, 7, 8, 9, 10))
        Get-OZOChildWriteTime -Path $Folder.FullName -Force -Oldest | Should -Be ([DateTime]::new(2020, 1, 2, 3, 4, 5))
        Get-OZOChildWriteTime -LiteralPath $Folder.FullName -Force | Should -Be ([DateTime]::new(2024, 6, 7, 8, 9, 10))
        Get-OZOChildWriteTime -LiteralPath $Folder.FullName -Force -Oldest | Should -Be ([DateTime]::new(2020, 1, 2, 3, 4, 5))
    }
    It "inspects a hidden folder named 'Lab [1]' with -LiteralPath and -Force, and with an escaped -Path and -Force" {
        $Folder = New-Item -ItemType Directory -Path (Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "Lab [1]")
        $File = New-Item -ItemType File -Path (Join-Path -Path $Folder.FullName -ChildPath "a.txt")
        $File.LastWriteTime = [DateTime]::new(2020, 1, 1)
        $Folder.Attributes = "Hidden, Directory"
        Get-OZOChildWriteTime -LiteralPath $Folder.FullName -Force | Should -Be ([DateTime]::new(2020, 1, 1))
        Get-OZOChildWriteTime -Path ([System.Management.Automation.WildcardPattern]::Escape($Folder.FullName)) -Force | Should -Be ([DateTime]::new(2020, 1, 1))
        # Without -Force, the hidden folder still isn't found
        (Get-OZOChildWriteTime -LiteralPath $Folder.FullName).ToString("s") | Should -Be $script:Epoch.ToString("s")
    }
    It "returns a hidden file's own write time when the file is given as the path with -Force, and 1970-01-01 00:00:00 without it" {
        $Folder = New-OZOTestFolder
        $Hidden = New-Item -ItemType File -Path (Join-Path -Path $Folder.FullName -ChildPath "hidden.txt")
        $Hidden.LastWriteTime = [DateTime]::new(2025, 1, 1)
        $Hidden.Attributes = "Hidden"
        Get-OZOChildWriteTime -LiteralPath $Hidden.FullName -Force | Should -Be ([DateTime]::new(2025, 1, 1))
        Get-OZOChildWriteTime -Path $Hidden.FullName -Force | Should -Be ([DateTime]::new(2025, 1, 1))
        (Get-OZOChildWriteTime -LiteralPath $Hidden.FullName).ToString("s") | Should -Be $script:Epoch.ToString("s")
        (Get-OZOChildWriteTime -Path $Hidden.FullName).ToString("s") | Should -Be $script:Epoch.ToString("s")
    }
    It "writes nothing with -LiteralPath and -Force" {
        $Folder = New-OZOTestTree
        $null = Get-OZOChildWriteTime -LiteralPath $Folder.FullName -Force
        Should -Invoke -ModuleName OZOFiles -CommandName New-Item -Times 0 -Exactly
        Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesProbeFile -Times 0 -Exactly
    }
}
