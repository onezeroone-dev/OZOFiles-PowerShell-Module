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
        It "writes its probe through the guarded New-Item and Remove-Item, inside the folder tested" {
            $Folder = New-OZOTestFolder
            $null = Test-OZOPath -Path $Folder.FullName -Writable
            Should -Invoke -ModuleName OZOFiles -CommandName New-Item -Times 1 -Exactly -ParameterFilter { ([String]$PesterBoundParameters.Path).StartsWith($Folder.FullName) }
            Should -Invoke -ModuleName OZOFiles -CommandName Remove-Item -Times 1 -Exactly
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
