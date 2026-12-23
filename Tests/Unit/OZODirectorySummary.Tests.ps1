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

Describe "Get-OZODirectorySummary review gaps (Contesta F3, F5, F7, F8, M03; PaulBlart)" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
        $script:Me = [System.Security.Principal.WindowsIdentity]::GetCurrent().User
    }
    It "lists each SID once: a child's explicit SID already on the folder, and one SID on two children" {
        $Folder = New-OZOTestTree
        $RootSids = @((Get-Acl -LiteralPath $Folder.FullName).GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]) | ForEach-Object { $_.IdentityReference.Value })
        $RootSids | Should -Contain $script:Me.Value
        ForEach ($Pair in @(@("a.txt", $script:Me.Value), @("a.txt", $script:ExplicitSid), @("b.txt", $script:ExplicitSid))) {
            $Child = Join-Path -Path $Folder.FullName -ChildPath $Pair[0]
            $Acl = Get-Acl -LiteralPath $Child
            $Acl.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new([System.Security.Principal.SecurityIdentifier]::new($Pair[1]), "Read", "Allow"))
            Set-Acl -LiteralPath $Child -AclObject $Acl
        }
        $Sids = @((Get-OZODirectorySummary -Path $Folder.FullName).objectSIDs)
        @($Sids | Where-Object { $_ -eq $script:Me.Value }).Count | Should -Be 1
        @($Sids | Where-Object { $_ -eq $script:ExplicitSid }).Count | Should -Be 1
        @($Sids | Select-Object -Unique).Count | Should -Be $Sids.Count
    }
    It "doesn't collect an inherited rule on a child, even when the folder doesn't have it (a same-volume move keeps inherited rules)" {
        $Source = New-OZOTestFolder
        $Acl = Get-Acl -LiteralPath $Source.FullName
        $Acl.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new([System.Security.Principal.SecurityIdentifier]::new($script:ExplicitSid), "Read", "ContainerInherit,ObjectInherit", "None", "Allow"))
        Set-Acl -LiteralPath $Source.FullName -AclObject $Acl
        $Moved = Join-Path -Path $Source.FullName -ChildPath "moved.bin"
        [System.IO.File]::WriteAllBytes($Moved, [Byte[]]@(1))
        $Folder = New-OZOTestFolder
        Move-Item -LiteralPath $Moved -Destination $Folder.FullName
        $Inherited = @((Get-Acl -LiteralPath (Join-Path -Path $Folder.FullName -ChildPath "moved.bin")).GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]) | Where-Object { $_.IdentityReference.Value -eq $script:ExplicitSid })
        $Inherited.Count | Should -Be 1
        $Inherited[0].IsInherited | Should -BeTrue
        (Get-OZODirectorySummary -Path $Folder.FullName).objectSIDs | Should -Not -Contain $script:ExplicitSid
    }
    It "skips hidden items, even the newest, without reporting them as problem or long paths, but counts system items (Q6 default, unchanged in 1.4.0)" {
        $Folder = New-OZOTestTree
        $Hidden = Join-Path -Path $Folder.FullName -ChildPath "hidden.bin"
        [System.IO.File]::WriteAllBytes($Hidden, (New-Object -TypeName Byte[] -ArgumentList 100))
        (Get-Item -LiteralPath $Hidden).LastWriteTime = [DateTime]::new(2026, 2, 2)
        (Get-Item -LiteralPath $Hidden).Attributes = "Hidden"
        # Adding the file updated the folder's own write time, which the summary starts from; set it back
        (Get-Item -LiteralPath $Folder.FullName).LastWriteTime = [DateTime]::new(2019, 1, 1)
        $Summary = Get-OZODirectorySummary -Path $Folder.FullName -LongLength 1
        $Summary.totalSizeBytes | Should -Be 15
        $Summary.newestChildWriteTime | Should -Be ([DateTime]::new(2025, 5, 5, 5, 5, 5))
        # Contesta's M47: a hidden item that was listed but couldn't be read would land in problemPaths
        @($Summary.problemPaths).Count | Should -Be 0
        @($Summary.longPaths).Count | Should -Be 4
        @($Summary.longPaths | Where-Object { $_.Name -eq "hidden.bin" }).Count | Should -Be 0
        $System = Join-Path -Path $Folder.FullName -ChildPath "system.bin"
        [System.IO.File]::WriteAllBytes($System, (New-Object -TypeName Byte[] -ArgumentList 20))
        (Get-Item -LiteralPath $System).Attributes = "System"
        (Get-OZODirectorySummary -Path $Folder.FullName).totalSizeBytes | Should -Be 35
    }
    It "doesn't validate, and logs one error, for a folder whose contents can't be listed" {
        $Folder = New-OZOTestTree
        $Acl = Get-Acl -LiteralPath $Folder.FullName
        $Deny = [System.Security.AccessControl.FileSystemAccessRule]::new($script:Me, "ListDirectory", "Deny")
        $Acl.AddAccessRule($Deny)
        Set-Acl -LiteralPath $Folder.FullName -AclObject $Acl
        Try {
            $Summary = Get-OZODirectorySummary -Path $Folder.FullName
        } Finally {
            $Acl = Get-Acl -LiteralPath $Folder.FullName
            $null = $Acl.RemoveAccessRule($Deny)
            Set-Acl -LiteralPath $Folder.FullName -AclObject $Acl
        }
        $Summary.Validates | Should -BeFalse
        $Summary.totalSizeBytes | Should -Be 0
        @($script:OZOTestLogMessages) | Should -Be @("Error: " + $Folder.FullName + " does not exist or is not readable.")
    }
    It "writes only the path and fixed text to the event log" {
        $Missing = Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "missing"
        $null = Get-OZODirectorySummary -Path $Missing
        Should -Invoke -ModuleName OZOFiles -CommandName Write-OZOProvider -Times 1 -Exactly -ParameterFilter { $PesterBoundParameters.Message -ceq ($Missing + " does not exist or is not readable.") -and $PesterBoundParameters.Level -ceq "Error" -and $PesterBoundParameters.Count -eq 2 }
    }
    It "summarises a file path as itself: its own size, write time and SIDs (characterised)" {
        $Folder = New-OZOTestTree
        $File = Join-Path -Path $Folder.FullName -ChildPath "b.txt"
        $Summary = Get-OZODirectorySummary -Path $File -LongLength 1
        $Summary.Validates | Should -BeTrue
        $Summary.Path | Should -Be $File
        $Summary.totalSizeBytes | Should -Be 5
        $Summary.newestChildWriteTime | Should -Be ([DateTime]::new(2021, 1, 1))
        @($Summary.longPaths | ForEach-Object { $_.FullName }) | Should -Be @($File)
        @($Summary.problemPaths).Count | Should -Be 0
        @($Summary.objectSIDs).Count | Should -BeGreaterThan 0
    }
    It "finishes, and doesn't count the target, with a junction loop and a junction that leads outside" {
        $Folder = New-OZOTestTree
        $Outside = New-OZOTestFolder
        [System.IO.File]::WriteAllBytes((Join-Path -Path $Outside.FullName -ChildPath "big.bin"), (New-Object -TypeName Byte[] -ArgumentList 1000))
        $Loop = Join-Path -Path $Folder.FullName -ChildPath "sub\loop"
        $Escape = Join-Path -Path $Folder.FullName -ChildPath "escape"
        $null = New-Item -ItemType Junction -Path $Loop -Target $Folder.FullName
        $null = New-Item -ItemType Junction -Path $Escape -Target $Outside.FullName
        Try {
            $Summary = Get-OZODirectorySummary -Path $Folder.FullName
            $Summary.Validates | Should -BeTrue
            $Summary.totalSizeBytes | Should -Be 15
            @($Summary.problemPaths).Count | Should -Be 0
            @($Summary.longPaths | Where-Object { $_.FullName -like ($Escape + "\*") -or $_.FullName -like ($Loop + "\*") }).Count | Should -Be 0
        } Finally {
            # Remove the junctions themselves, never their targets
            ForEach ($Junction in @($Loop, $Escape)) { If ([System.IO.Directory]::Exists($Junction)) { [System.IO.Directory]::Delete($Junction) } }
        }
        Test-Path -LiteralPath (Join-Path -Path $Outside.FullName -ChildPath "big.bin") | Should -BeTrue
    }
}

Describe "Get-OZODirectorySummary follow-ups (Contesta M10, M05)" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
    }
    It "lists a SID once when the folder's own access rules name it twice" {
        $Folder = New-OZOTestTree
        $Acl = Get-Acl -LiteralPath $Folder.FullName
        $Sid = [System.Security.Principal.SecurityIdentifier]::new($script:ExplicitSid)
        # Different rights and inheritance keep the two entries apart
        $Acl.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new($Sid, "Read", "None", "None", "Allow"))
        $Acl.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new($Sid, "Write", "ObjectInherit", "InheritOnly", "Allow"))
        Set-Acl -LiteralPath $Folder.FullName -AclObject $Acl
        @((Get-Acl -LiteralPath $Folder.FullName).GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]) | Where-Object { $_.IdentityReference.Value -eq $script:ExplicitSid }).Count | Should -BeGreaterThan 1
        $Sids = @((Get-OZODirectorySummary -Path $Folder.FullName).objectSIDs)
        @($Sids | Where-Object { $_ -eq $script:ExplicitSid }).Count | Should -Be 1
    }
    It "reads a child named 'x[' (an invalid wildcard pattern) and its contents, without problem paths" {
        $Folder = New-OZOTestFolder
        [System.IO.File]::WriteAllBytes((Join-Path -Path $Folder.FullName -ChildPath "x["), [Byte[]]@(1, 2))
        $Sub = New-Item -ItemType Directory -Path (Join-Path -Path $Folder.FullName -ChildPath "y[")
        [System.IO.File]::WriteAllBytes((Join-Path -Path $Sub.FullName -ChildPath "z[.bin"), [Byte[]]@(1, 2, 3))
        $Summary = Get-OZODirectorySummary -Path $Folder.FullName -LongLength 1
        @($Summary.problemPaths).Count | Should -Be 0
        $Summary.totalSizeBytes | Should -Be 5
        @($Summary.longPaths).Count | Should -Be 3
    }
}

Describe "Get-OZODirectorySummary -LiteralPath and -Force (Q5, Q6, opt-in in 1.4.0)" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
    }
    It "summarises an existing folder named 'Lab [1]', unescaped, with -LiteralPath and its aliases" {
        $Folder = New-Item -ItemType Directory -Path (Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "Lab [1]")
        [System.IO.File]::WriteAllBytes((Join-Path -Path $Folder.FullName -ChildPath "x [2].txt"), [Byte[]]@(1, 2))
        ForEach ($Summary in @((Get-OZODirectorySummary -LiteralPath $Folder.FullName), (Get-OZODirectorySummary -PSPath $Folder.FullName), (Get-OZODirectorySummary -LP $Folder.FullName))) {
            $Summary.Validates | Should -BeTrue
            $Summary.Path | Should -Be $Folder.FullName
            $Summary.totalSizeBytes | Should -Be 2
            @($Summary.problemPaths).Count | Should -Be 0
        }
        $script:OZOTestLogMessages.Count | Should -Be 0
    }
    It "accepts a TestDrive: (PSDrive) path with -LiteralPath and stores the full path" {
        $Parent = New-OZOTestFolder
        $Folder = New-Item -ItemType Directory -Path (Join-Path -Path $Parent.FullName -ChildPath "Lab [1]")
        $Summary = Get-OZODirectorySummary -LiteralPath ("TestDrive:\" + $Parent.Name + "\Lab [1]") -LongLength 10
        $Summary.Validates | Should -BeTrue
        $Summary.Path | Should -Be $Folder.FullName
        $Summary.longLength | Should -Be 10
    }
    It "doesn't validate, and logs one error, for a -LiteralPath that doesn't exist, including an escaped one" {
        $Folder = New-Item -ItemType Directory -Path (Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "Lab [1]")
        $Escaped = [System.Management.Automation.WildcardPattern]::Escape($Folder.FullName)
        $Summary = Get-OZODirectorySummary -LiteralPath $Escaped
        $Summary.Validates | Should -BeFalse
        @($script:OZOTestLogMessages) | Should -Be @("Error: " + $Escaped + " does not exist or is not readable.")
    }
    It "still reads -Path as wildcards: 'Lab [1]' unescaped doesn't validate, and a positional path binds to Path" {
        $Folder = New-Item -ItemType Directory -Path (Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "Lab [1]")
        [System.IO.File]::WriteAllBytes((Join-Path -Path $Folder.FullName -ChildPath "a.txt"), [Byte[]]@(1, 2))
        (Get-OZODirectorySummary -Path $Folder.FullName).Validates | Should -BeFalse
        $Positional = Get-OZODirectorySummary 5 ([System.Management.Automation.WildcardPattern]::Escape($Folder.FullName))
        $Positional.Validates | Should -BeTrue
        $Positional.longLength | Should -Be 5
        $Positional.totalSizeBytes | Should -Be 2
    }
    It "includes hidden items, and the contents of hidden folders, with -Force, without reporting them as problem paths" {
        $Folder = New-OZOTestTree
        $Hidden = Join-Path -Path $Folder.FullName -ChildPath "hidden.bin"
        [System.IO.File]::WriteAllBytes($Hidden, (New-Object -TypeName Byte[] -ArgumentList 100))
        # Give the hidden file an explicit rule for a SID found nowhere else, before hiding it
        $Acl = Get-Acl -LiteralPath $Hidden
        $Acl.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new([System.Security.Principal.SecurityIdentifier]::new($script:ExplicitSid), "Read", "Allow"))
        Set-Acl -LiteralPath $Hidden -AclObject $Acl
        (Get-Item -LiteralPath $Hidden).LastWriteTime = [DateTime]::new(2026, 2, 2)
        (Get-Item -LiteralPath $Hidden).Attributes = "Hidden"
        $HiddenSub = New-Item -ItemType Directory -Path (Join-Path -Path $Folder.FullName -ChildPath "hiddensub")
        [System.IO.File]::WriteAllBytes((Join-Path -Path $HiddenSub.FullName -ChildPath "inner.bin"), (New-Object -TypeName Byte[] -ArgumentList 1000))
        (Get-Item -LiteralPath (Join-Path -Path $HiddenSub.FullName -ChildPath "inner.bin")).LastWriteTime = [DateTime]::new(2020, 1, 1)
        $HiddenSub.LastWriteTime = [DateTime]::new(2020, 1, 1)
        $HiddenSub.Attributes = "Hidden, Directory"
        # Adding items updated the folder's own write time, which the summary starts from; set it back
        (Get-Item -LiteralPath $Folder.FullName).LastWriteTime = [DateTime]::new(2019, 1, 1)
        ForEach ($Summary in @((Get-OZODirectorySummary -Path $Folder.FullName -LongLength 1 -Force), (Get-OZODirectorySummary -LiteralPath $Folder.FullName -LongLength 1 -Force))) {
            $Summary.Validates | Should -BeTrue
            $Summary.totalSizeBytes | Should -Be 1115
            $Summary.newestChildWriteTime | Should -Be ([DateTime]::new(2026, 2, 2))
            @($Summary.problemPaths).Count | Should -Be 0
            @($Summary.longPaths | ForEach-Object { $_.Name } | Sort-Object) | Should -Be @("a.txt", "b.txt", "c.txt", "hidden.bin", "hiddensub", "inner.bin", "sub")
            $Summary.objectSIDs | Should -Contain $script:ExplicitSid
        }
        # Default unchanged: neither hidden item, nor the hidden folder's contents, nor the hidden file's SID
        $Default = Get-OZODirectorySummary -Path $Folder.FullName -LongLength 1
        $Default.totalSizeBytes | Should -Be 15
        @($Default.longPaths).Count | Should -Be 4
        @($Default.problemPaths).Count | Should -Be 0
        $Default.objectSIDs | Should -Not -Contain $script:ExplicitSid
    }
    It "finishes with -Force, and doesn't count the target, with a junction loop and a hidden junction that leads outside" {
        $Folder = New-OZOTestTree
        $Outside = New-OZOTestFolder
        [System.IO.File]::WriteAllBytes((Join-Path -Path $Outside.FullName -ChildPath "big.bin"), (New-Object -TypeName Byte[] -ArgumentList 1000))
        $Loop = Join-Path -Path $Folder.FullName -ChildPath "sub\loop"
        $Escape = Join-Path -Path $Folder.FullName -ChildPath "escape"
        $null = New-Item -ItemType Junction -Path $Loop -Target $Folder.FullName
        $EscapeItem = New-Item -ItemType Junction -Path $Escape -Target $Outside.FullName
        $EscapeItem.Attributes = $EscapeItem.Attributes -bor [System.IO.FileAttributes]::Hidden
        Try {
            $Summary = Get-OZODirectorySummary -LiteralPath $Folder.FullName -Force
            $Summary.Validates | Should -BeTrue
            $Summary.totalSizeBytes | Should -Be 15
            @($Summary.problemPaths).Count | Should -Be 0
            @($Summary.longPaths | Where-Object { $_.FullName -like ($Escape + "\*") -or $_.FullName -like ($Loop + "\*") }).Count | Should -Be 0
        } Finally {
            # Remove the junctions themselves, never their targets
            ForEach ($Junction in @($Loop, $Escape)) { If ([System.IO.Directory]::Exists($Junction)) { [System.IO.Directory]::Delete($Junction) } }
        }
        Test-Path -LiteralPath (Join-Path -Path $Outside.FullName -ChildPath "big.bin") | Should -BeTrue
    }
    It "doesn't validate a hidden folder given as the path without -Force, and logs an error (unchanged in 1.4.0)" {
        $Folder = New-OZOTestTree
        (Get-Item -LiteralPath $Folder.FullName).Attributes = "Hidden, Directory"
        (Get-OZODirectorySummary -LiteralPath $Folder.FullName).Validates | Should -BeFalse
        (Get-OZODirectorySummary -Path $Folder.FullName).Validates | Should -BeFalse
        (Invoke-OZOInModule -ScriptBlock { Param ($P) [OZODirectorySummary]::new(1, $P) } -ArgumentList $Folder.FullName).Validates | Should -BeFalse
        (Invoke-OZOInModule -ScriptBlock { Param ($P) [OZODirectorySummary]::new(1, $P, $true, $false) } -ArgumentList $Folder.FullName).Validates | Should -BeFalse
        $script:OZOTestLogMessages.Count | Should -Be 4
    }
    It "summarises a hidden folder given as the path with -Force, as Get-Item -Force finds it (D10)" {
        $Folder = New-OZOTestTree
        (Get-Item -LiteralPath $Folder.FullName).Attributes = "Hidden, Directory"
        $FromClass = Invoke-OZOInModule -ScriptBlock { Param ($P) [OZODirectorySummary]::new(256, $P, $false, $true) } -ArgumentList $Folder.FullName
        ForEach ($Summary in @((Get-OZODirectorySummary -LiteralPath $Folder.FullName -Force), (Get-OZODirectorySummary -Path $Folder.FullName -Force), $FromClass)) {
            $Summary.Validates | Should -BeTrue
            $Summary.Path | Should -Be $Folder.FullName
            $Summary.totalSizeBytes | Should -Be 15
            $Summary.newestChildWriteTime | Should -Be ([DateTime]::new(2025, 5, 5, 5, 5, 5))
            @($Summary.problemPaths).Count | Should -Be 0
            @($Summary.objectSIDs).Count | Should -BeGreaterThan 0
        }
        $script:OZOTestLogMessages.Count | Should -Be 0
    }
    It "summarises a hidden folder named 'Lab [1]' with -LiteralPath and -Force, and with an escaped -Path and -Force" {
        $Folder = New-Item -ItemType Directory -Path (Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "Lab [1]")
        [System.IO.File]::WriteAllBytes((Join-Path -Path $Folder.FullName -ChildPath "x.txt"), [Byte[]]@(1, 2))
        $Folder.Attributes = "Hidden, Directory"
        ForEach ($Summary in @((Get-OZODirectorySummary -LiteralPath $Folder.FullName -Force), (Get-OZODirectorySummary -Path ([System.Management.Automation.WildcardPattern]::Escape($Folder.FullName)) -Force))) {
            $Summary.Validates | Should -BeTrue
            $Summary.Path | Should -Be $Folder.FullName
            $Summary.totalSizeBytes | Should -Be 2
        }
        (Get-OZODirectorySummary -LiteralPath $Folder.FullName).Validates | Should -BeFalse
    }
    It "keeps the four-argument constructor's defaults the same as the two-argument constructor's" {
        $Folder = New-OZOTestTree
        $Hidden = Join-Path -Path $Folder.FullName -ChildPath "hidden.bin"
        [System.IO.File]::WriteAllBytes($Hidden, [Byte[]]@(1))
        (Get-Item -LiteralPath $Hidden).Attributes = "Hidden"
        $Two = Invoke-OZOInModule -ScriptBlock { Param ($P) [OZODirectorySummary]::new(1, $P) } -ArgumentList $Folder.FullName
        $Four = Invoke-OZOInModule -ScriptBlock { Param ($P) [OZODirectorySummary]::new(1, $P, $false, $false) } -ArgumentList $Folder.FullName
        $Two.totalSizeBytes | Should -Be 15
        $Four.totalSizeBytes | Should -Be 15
        @($Two.longPaths).Count | Should -Be @($Four.longPaths).Count
    }
}
