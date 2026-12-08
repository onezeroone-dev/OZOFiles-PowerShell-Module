BeforeAll {
    # Load the module under test
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Import-OZOFilesUnderTest.ps1")
    # A well-known SID that a fresh TestDrive folder doesn't inherit: BUILTIN\Backup Operators
    $script:ExplicitSid = "S-1-5-32-551"

    Function New-OZOTestTree {
        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper that creates files only under the TestDrive: drive, which Pester removes after the run.')]
        [CmdletBinding()]
        Param ()
        # Creates a folder with two files (3 and 5 bytes) and a subfolder with one file (7 bytes), with known write times, and returns the folder
        $Folder = New-OZOTestFolder
        $Sub = New-Item -ItemType Directory -Path (Join-Path -Path $Folder.FullName -ChildPath "sub")
        [System.IO.File]::WriteAllBytes((Join-Path -Path $Folder.FullName -ChildPath "a.txt"), [Byte[]]@(1, 2, 3))
        [System.IO.File]::WriteAllBytes((Join-Path -Path $Folder.FullName -ChildPath "b.txt"), [Byte[]]@(1, 2, 3, 4, 5))
        [System.IO.File]::WriteAllBytes((Join-Path -Path $Sub.FullName -ChildPath "c.txt"), [Byte[]]@(1, 2, 3, 4, 5, 6, 7))
        ForEach ($Item in @(Get-ChildItem -LiteralPath $Folder.FullName -Recurse)) { $Item.LastWriteTime = [DateTime]::new(2021, 1, 1) }
        (Get-Item -LiteralPath (Join-Path -Path $Sub.FullName -ChildPath "c.txt")).LastWriteTime = [DateTime]::new(2025, 5, 5, 5, 5, 5)
        (Get-Item -LiteralPath $Folder.FullName).LastWriteTime = [DateTime]::new(2019, 1, 1)
        return $Folder
    }
}

Describe "Get-OZODirectorySummary and the OZODirectorySummary class" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
    }
    Context "A folder with content" {
        It "returns an OZODirectorySummary that validates, with the full path" {
            $Folder = New-OZOTestTree
            $Summary = Get-OZODirectorySummary -Path ("TestDrive:\" + $Folder.Name)
            $Summary.GetType().Name | Should -Be "OZODirectorySummary"
            $Summary.Validates | Should -BeTrue
            $Summary.Path | Should -Be $Folder.FullName
            $Summary.longLength | Should -Be 256
            $script:OZOTestLogMessages.Count | Should -Be 0
        }
        It "adds up the size of every file, recursively" {
            $Folder = New-OZOTestTree
            (Get-OZODirectorySummary -Path $Folder.FullName).totalSizeBytes | Should -Be 15
        }
        It "doesn't count folders as problem paths" {
            $Folder = New-OZOTestTree
            @((Get-OZODirectorySummary -Path $Folder.FullName).problemPaths).Count | Should -Be 0
        }
        It "handles children and folders whose names contain wildcard characters ([ and ])" {
            $Folder = New-OZOTestFolder
            $Bracket = New-Item -ItemType Directory -Path (Join-Path -Path $Folder.FullName -ChildPath "Lab [1]")
            [System.IO.File]::WriteAllBytes((Join-Path -Path $Bracket.FullName -ChildPath "x [2].txt"), [Byte[]]@(1, 2))
            $Summary = Get-OZODirectorySummary -Path $Folder.FullName
            @($Summary.problemPaths).Count | Should -Be 0
            $Summary.totalSizeBytes | Should -Be 2
            $Inner = Get-OZODirectorySummary -Path ($Bracket.FullName -replace '\[', '`[' -replace '\]', '`]')
            $Inner.Validates | Should -BeTrue
            $Inner.Path | Should -Be $Bracket.FullName
            $Inner.totalSizeBytes | Should -Be 2
        }
        It "summarises a folder whose own access rules name ALL APPLICATION PACKAGES (S-1-15-2-1), which doesn't translate back to a SID" {
            $Folder = New-OZOTestTree
            $Acl = Get-Acl -LiteralPath $Folder.FullName
            $Acl.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new([System.Security.Principal.SecurityIdentifier]::new("S-1-15-2-1"), "Read", "Allow"))
            Set-Acl -LiteralPath $Folder.FullName -AclObject $Acl
            $Result = Invoke-OZOOutsideTry -ScriptBlock { Param ($P) Get-OZODirectorySummary -Path $P } -ArgumentList $Folder.FullName
            $Result.Errors.Count | Should -Be 0
            @($Result.Output).Count | Should -Be 1
            $Result.Output[0].Validates | Should -BeTrue
            $Result.Output[0].objectSIDs | Should -Contain "S-1-15-2-1"
            $Result.Output[0].totalSizeBytes | Should -Be 15
        }
        It "collects, and doesn't report as problem paths, children with explicit rules for <Name>" -ForEach @(
            @{ Name = "ALL APPLICATION PACKAGES"; Sid = "S-1-15-2-1" }
            @{ Name = "an unknown domain account"; Sid = "S-1-5-21-1-2-3-4242" }
        ) {
            $Folder = New-OZOTestTree
            $Child = Join-Path -Path $Folder.FullName -ChildPath "a.txt"
            $Acl = Get-Acl -LiteralPath $Child
            $Acl.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new([System.Security.Principal.SecurityIdentifier]::new($Sid), "Read", "Allow"))
            Set-Acl -LiteralPath $Child -AclObject $Acl
            $Summary = Get-OZODirectorySummary -Path $Folder.FullName
            @($Summary.problemPaths).Count | Should -Be 0
            $Summary.objectSIDs | Should -Contain $Sid
            $Summary.totalSizeBytes | Should -Be 15
        }
        It "finds the newest write time among the children" {
            $Folder = New-OZOTestTree
            (Get-OZODirectorySummary -Path $Folder.FullName).newestChildWriteTime | Should -Be ([DateTime]::new(2025, 5, 5, 5, 5, 5))
        }
        It "lists every child whose full path is at least LongLength characters" {
            $Folder = New-OZOTestTree
            # Only the nested file's full path is as long as the folder path plus "\sub\c.txt"
            $Length = ($Folder.FullName + "\sub\c.txt").Length
            $Summary = Get-OZODirectorySummary -Path $Folder.FullName -LongLength $Length
            @($Summary.longPaths | ForEach-Object { $_.Name }) | Should -Be @("c.txt")
            @((Get-OZODirectorySummary -Path $Folder.FullName -LongLength 1).longPaths).Count | Should -Be 4
        }
        It "collects the SIDs on the folder's own ACL, including inherited entries" {
            $Folder = New-OZOTestTree
            $Expected = @((Get-Acl -LiteralPath $Folder.FullName).Access | ForEach-Object { $_.IdentityReference.Translate([System.Security.Principal.SecurityIdentifier]).Value } | Select-Object -Unique)
            $Expected.Count | Should -BeGreaterThan 0
            $Summary = Get-OZODirectorySummary -Path $Folder.FullName
            ForEach ($Sid in $Expected) { $Summary.objectSIDs | Should -Contain $Sid }
            @($Summary.objectSIDs | Select-Object -Unique).Count | Should -Be @($Summary.objectSIDs).Count
        }
        It "collects the SID of an explicit (not inherited) entry on a child item" {
            $Folder = New-OZOTestTree
            $Child = Join-Path -Path $Folder.FullName -ChildPath "a.txt"
            $Acl = Get-Acl -LiteralPath $Child
            $Acl.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new([System.Security.Principal.SecurityIdentifier]::new($script:ExplicitSid), "Read", "Allow"))
            Set-Acl -LiteralPath $Child -AclObject $Acl
            (Get-OZODirectorySummary -Path $Folder.FullName -LongLength 1).objectSIDs | Should -Contain $script:ExplicitSid
            # The folder itself doesn't carry the SID, so the child's entry is the only source
            @((Get-Acl -LiteralPath $Folder.FullName).Access | ForEach-Object { $_.IdentityReference.Translate([System.Security.Principal.SecurityIdentifier]).Value }) | Should -Not -Contain $script:ExplicitSid
        }
        It "records a child that can't be read as a problem path, with an ErrorMessage, and carries on" {
            $Folder = New-OZOTestTree
            $Bad = Join-Path -Path $Folder.FullName -ChildPath "b.txt"
            Mock -ModuleName OZOFiles -CommandName Get-Item -MockWith { Microsoft.PowerShell.Management\Get-Item @PesterBoundParameters }
            Mock -ModuleName OZOFiles -CommandName Get-Item -ParameterFilter { (@($PesterBoundParameters.Path) + @($PesterBoundParameters.LiteralPath)) -contains $Bad } -MockWith { throw "Access to the path is denied (test)" }
            $Summary = Get-OZODirectorySummary -Path $Folder.FullName
            @($Summary.problemPaths | ForEach-Object { $_.Name }) | Should -Be @("b.txt")
            [String]$Summary.problemPaths[0].ErrorMessage | Should -BeLike "*denied (test)*"
            $Summary.totalSizeBytes | Should -Be 10
        }
    }
    Context "An empty folder" {
        It "validates, logs nothing, and reports the folder's own write time" {
            $Folder = New-OZOTestFolder
            (Get-Item -LiteralPath $Folder.FullName).LastWriteTime = [DateTime]::new(2018, 8, 8)
            $Summary = Get-OZODirectorySummary -Path $Folder.FullName
            $Summary.Validates | Should -BeTrue
            $Summary.totalSizeBytes | Should -Be 0
            $Summary.newestChildWriteTime | Should -Be ([DateTime]::new(2018, 8, 8))
            @($Summary.objectSIDs).Count | Should -BeGreaterThan 0
            $script:OZOTestLogMessages.Count | Should -Be 0
        }
    }
    Context "A path that doesn't exist" {
        It "doesn't validate, and logs one error through Write-OZOProvider" {
            $Missing = Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "missing"
            $Summary = Get-OZODirectorySummary -Path $Missing
            $Summary.Validates | Should -BeFalse
            $Summary.totalSizeBytes | Should -Be 0
            Should -Invoke -ModuleName OZOFiles -CommandName Write-OZOProvider -Times 1 -Exactly -ParameterFilter { $PesterBoundParameters.Level -eq "Error" }
            $script:OZOTestLogMessages[0] | Should -BeLike "*does not exist or is not readable*"
        }
    }
    Context "Public interface (backwards compatibility guard)" {
        It "keeps the public properties of OZODirectorySummary with their types" {
            $Properties = @{}
            Invoke-OZOInModule -ScriptBlock { [OZODirectorySummary].GetProperties() } | ForEach-Object { $Properties[$_.Name] = $_.PropertyType.FullName }
            $Properties["Validates"] | Should -Be "System.Boolean"
            $Properties["newestChildWriteTime"] | Should -Be "System.DateTime"
            $Properties["longLength"] | Should -Be "System.Int32"
            $Properties["totalSizeBytes"] | Should -Be "System.Int64"
            $Properties["Path"] | Should -Be "System.String"
        }
        It "keeps the list properties as generic lists of the same element types" {
            $Types = Invoke-OZOInModule -ScriptBlock { [OZODirectorySummary].GetProperties() | Where-Object { $_.Name -in @("longPaths", "problemPaths", "objectSIDs") } }
            @($Types).Count | Should -Be 3
            ForEach ($Type in $Types) {
                $Type.PropertyType.GetGenericTypeDefinition() | Should -Be ([System.Collections.Generic.List`1])
            }
            ($Types | Where-Object { $_.Name -eq "longPaths" }).PropertyType.GetGenericArguments()[0] | Should -Be ([System.IO.FileSystemInfo])
            ($Types | Where-Object { $_.Name -eq "problemPaths" }).PropertyType.GetGenericArguments()[0] | Should -Be ([System.IO.FileSystemInfo])
            ($Types | Where-Object { $_.Name -eq "objectSIDs" }).PropertyType.GetGenericArguments()[0] | Should -Be ([String])
        }
        It "keeps the two-argument constructor (LongLength, Path)" {
            $Folder = New-OZOTestFolder
            $Summary = Invoke-OZOInModule -ScriptBlock { Param ($P) [OZODirectorySummary]::new(10, $P) } -ArgumentList $Folder.FullName
            $Summary.longLength | Should -Be 10
            $Summary.Validates | Should -BeTrue
        }
    }
}
