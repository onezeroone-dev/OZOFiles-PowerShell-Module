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
    It "returns True for a read-only file, which can't be opened for writing (kept behaviour; the help documents it)" {
        $ReadOnly = Join-Path -Path $script:Folder.FullName -ChildPath "readonly.txt"
        Set-Content -LiteralPath $ReadOnly -Value "x"
        (Get-Item -LiteralPath $ReadOnly).IsReadOnly = $true
        Get-OZOFileIsLocked -Path $ReadOnly | Should -BeTrue
    }
    It "returns True for a read-only file held open by another program" {
        $ReadOnly = Join-Path -Path $script:Folder.FullName -ChildPath "readonly-held.txt"
        Set-Content -LiteralPath $ReadOnly -Value "x"
        (Get-Item -LiteralPath $ReadOnly).IsReadOnly = $true
        $Reader = [System.IO.File]::Open($ReadOnly, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
        Try {
            Get-OZOFileIsLocked -Path $ReadOnly | Should -BeTrue
        } Finally {
            $Reader.Dispose()
        }
    }
    It "returns True for a file held open by a program that lets others read and write it" {
        $Shared = Join-Path -Path $script:Folder.FullName -ChildPath "shared.txt"
        Set-Content -LiteralPath $Shared -Value "x"
        $Other = [System.IO.File]::Open($Shared, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::ReadWrite)
        Try {
            Get-OZOFileIsLocked -Path $Shared | Should -BeTrue
        } Finally {
            $Other.Dispose()
        }
    }
    It "returns True for a file the account can't write, and False for one it can write but not read (kept behaviour)" {
        $Me = [System.Security.Principal.WindowsIdentity]::GetCurrent().User
        $NoWrite = Join-Path -Path $script:Folder.FullName -ChildPath "nowrite.txt"
        $NoRead = Join-Path -Path $script:Folder.FullName -ChildPath "noread.txt"
        Set-Content -LiteralPath $NoWrite -Value "x"
        Set-Content -LiteralPath $NoRead -Value "x"
        $DenyWrite = [System.Security.AccessControl.FileSystemAccessRule]::new($Me, "WriteData", "Deny")
        $DenyRead = [System.Security.AccessControl.FileSystemAccessRule]::new($Me, "ReadData", "Deny")
        $Acl = Get-Acl -LiteralPath $NoWrite; $Acl.AddAccessRule($DenyWrite); Set-Acl -LiteralPath $NoWrite -AclObject $Acl
        $Acl = Get-Acl -LiteralPath $NoRead; $Acl.AddAccessRule($DenyRead); Set-Acl -LiteralPath $NoRead -AclObject $Acl
        Try {
            Get-OZOFileIsLocked -Path $NoWrite | Should -BeTrue
            Get-OZOFileIsLocked -Path $NoRead | Should -BeFalse
        } Finally {
            $Acl = Get-Acl -LiteralPath $NoWrite; $null = $Acl.RemoveAccessRule($DenyWrite); Set-Acl -LiteralPath $NoWrite -AclObject $Acl
            $Acl = Get-Acl -LiteralPath $NoRead; $null = $Acl.RemoveAccessRule($DenyRead); Set-Acl -LiteralPath $NoRead -AclObject $Acl
        }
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