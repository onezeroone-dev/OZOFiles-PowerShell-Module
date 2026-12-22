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