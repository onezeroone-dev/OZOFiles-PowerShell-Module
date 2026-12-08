BeforeAll {
    # Load the module under test
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Import-OZOFilesUnderTest.ps1")
}

Describe "Get-OZOFileIsLocked" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
        $script:Folder = New-OZOTestFolder
        $script:Free = Join-Path -Path $script:Folder.FullName -ChildPath "free.txt"
        $script:Held = Join-Path -Path $script:Folder.FullName -ChildPath "held.txt"
        Set-Content -LiteralPath $script:Free -Value "free"
        Set-Content -LiteralPath $script:Held -Value "held"
        # Hold one file open with no sharing, as another program would
        $script:Stream = [System.IO.File]::Open($script:Held, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
    }
    AfterEach {
        $script:Stream.Dispose()
    }
    It "returns False for a file that isn't open elsewhere" {
        Get-OZOFileIsLocked -Path $script:Free | Should -BeFalse
    }
    It "returns True for a file held open with no sharing" {
        Get-OZOFileIsLocked -Path $script:Held | Should -BeTrue
    }
    It "returns False for a folder" {
        Get-OZOFileIsLocked -Path $script:Folder.FullName | Should -BeFalse
    }
    It "returns False for a path that doesn't exist" {
        Get-OZOFileIsLocked -Path (Join-Path -Path $script:Folder.FullName -ChildPath "missing.txt") | Should -BeFalse
    }
    It "returns True for a read-only file (held: open question Q4; the help says False)" {
        $ReadOnly = Join-Path -Path $script:Folder.FullName -ChildPath "readonly.txt"
        Set-Content -LiteralPath $ReadOnly -Value "x"
        (Get-Item -LiteralPath $ReadOnly).IsReadOnly = $true
        Get-OZOFileIsLocked -Path $ReadOnly | Should -BeTrue
    }
    It "doesn't change a file it checks" {
        $Before = (Get-Item -LiteralPath $script:Free).LastWriteTimeUtc
        $Hash = (Get-FileHash -LiteralPath $script:Free).Hash
        $null = Get-OZOFileIsLocked -Path $script:Free
        (Get-Item -LiteralPath $script:Free).LastWriteTimeUtc | Should -Be $Before
        (Get-FileHash -LiteralPath $script:Free).Hash | Should -Be $Hash
    }
    It "returns one result for each piped path, in order" {
        $Results = @($script:Held, $script:Free, $script:Held | Get-OZOFileIsLocked)
        $Results.Count | Should -Be 3
        $Results[0] | Should -BeTrue
        $Results[1] | Should -BeFalse
        $Results[2] | Should -BeTrue
    }
    It "returns one result for each piped Get-ChildItem item (FullName and PSPath aliases)" {
        $Results = @(Get-ChildItem -LiteralPath $script:Folder.FullName -File | Sort-Object -Property Name | Get-OZOFileIsLocked)
        $Results.Count | Should -Be 2
        $Results[0] | Should -BeFalse
        $Results[1] | Should -BeTrue
    }
    It "returns one result for each element of a -Path array, in order" {
        $Results = @(Get-OZOFileIsLocked -Path @($script:Free, $script:Held))
        $Results.Count | Should -Be 2
        $Results[0] | Should -BeFalse
        $Results[1] | Should -BeTrue
    }
}

Describe "Get-OZOFileIsLocked held behaviour (Contesta F4)" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
    }
    It "returns False for a locked file named 'x [2].txt' (held Q5: the brackets are wildcard characters)" {
        $File = Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "x [2].txt"
        Set-Content -LiteralPath $File -Value "x"
        $Stream = [System.IO.File]::Open($File, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
        Try {
            Get-OZOFileIsLocked -Path $File | Should -BeFalse
        } Finally {
            $Stream.Dispose()
        }
    }
}