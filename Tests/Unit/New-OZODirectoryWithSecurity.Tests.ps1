BeforeAll {
    # Load the module under test
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Import-OZOFilesUnderTest.ps1")
    # The unelevated test account's SID; the suite refuses to run elevated
    $script:MySid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value

    Function New-TestSecurity {
        # Returns a protected DirectorySecurity that gives this account and SYSTEM full control, so the tests can still remove the folder; with Owner, it names that owner
        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper that builds an access control list in memory; it changes nothing on the system.')]
        Param ([String]$Owner = $null)
        $Security = [System.Security.AccessControl.DirectorySecurity]::new()
        $Security.SetAccessRuleProtection($true, $false)
        ForEach ($Sid in @($script:MySid, "S-1-5-18")) {
            $Security.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new([System.Security.Principal.SecurityIdentifier]::new($Sid), [System.Security.AccessControl.FileSystemRights]::FullControl, [System.Security.AccessControl.InheritanceFlags]"ContainerInherit, ObjectInherit", [System.Security.AccessControl.PropagationFlags]::None, [System.Security.AccessControl.AccessControlType]::Allow))
        }
        If ([String]::IsNullOrEmpty($Owner) -eq $false) { $Security.SetOwner([System.Security.Principal.SecurityIdentifier]::new($Owner)) }
        return $Security
    }
    Function Get-TestRuleSid {
        # Returns the sorted SIDs of a folder's explicit rules
        Param ([String]$Path)
        @((Get-Acl -LiteralPath $Path).GetAccessRules($true, $false, [System.Security.Principal.SecurityIdentifier]) | ForEach-Object { $_.IdentityReference.Value } | Sort-Object)
    }
}

Describe "New-OZODirectoryWithSecurity" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
        $script:Folder = New-OZOTestFolder
        $script:Target = Join-Path -Path $script:Folder.FullName -ChildPath "new"
    }
    It "creates the folder with the access control list, and returns it" {
        $Result = New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security (New-TestSecurity)
        $Result | Should -BeOfType ([System.IO.DirectoryInfo])
        $Result.FullName | Should -Be $script:Target
        (Get-Acl -LiteralPath $script:Target).AreAccessRulesProtected | Should -BeTrue
        Get-TestRuleSid -Path $script:Target | Should -Be (@($script:MySid, "S-1-5-18") | Sort-Object)
        Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesDirectoryWithAcl -Times 1 -Exactly
    }
    It "raises a DirectoryNotFoundException, and creates nothing, when the parent folder is missing and CreateParents isn't used" {
        $Deep = Join-Path -Path $script:Target -ChildPath "child"
        { New-OZODirectoryWithSecurity -LiteralPath $Deep -Security (New-TestSecurity) } | Should -Throw -ExceptionType ([System.IO.DirectoryNotFoundException]) -ExpectedMessage "*CreateParents*"
        Test-Path -LiteralPath $script:Target | Should -BeFalse
        Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesDirectoryWithAcl -Times 0 -Exactly
    }
    It "with CreateParents, creates missing parent folders one level at a time with the same access control list" {
        $Deep = Join-Path -Path $script:Target -ChildPath "child"
        $null = New-OZODirectoryWithSecurity -LiteralPath $Deep -Security (New-TestSecurity) -CreateParents
        ForEach ($Path in @($script:Target, $Deep)) {
            (Get-Acl -LiteralPath $Path).AreAccessRulesProtected | Should -BeTrue -Because $Path
            Get-TestRuleSid -Path $Path | Should -Be (@($script:MySid, "S-1-5-18") | Sort-Object)
        }
        Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesDirectoryWithAcl -Times 1 -Exactly -ParameterFilter { $LiteralPath -eq $script:Target }
        Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesDirectoryWithAcl -Times 1 -Exactly -ParameterFilter { $LiteralPath -eq $Deep }
    }
    It "with CreateParents, raises an UnauthorizedAccessException, and goes no deeper, when a parent it creates doesn't match (another account won the race)" {
        $Deep = Join-Path -Path $script:Target -ChildPath "child"
        # The wrapper creates an ordinary folder, as if another account had created the parent between the check and the creation
        Mock -ModuleName OZOFiles -CommandName New-OZOFilesDirectoryWithAcl -MockWith { $null = [System.IO.Directory]::CreateDirectory($LiteralPath) }
        { New-OZODirectoryWithSecurity -LiteralPath $Deep -Security (New-TestSecurity) -CreateParents } | Should -Throw -ExceptionType ([System.UnauthorizedAccessException]) -ExpectedMessage ("*'" + $script:Target + "'*doesn't match*")
        Test-Path -LiteralPath $Deep | Should -BeFalse
        Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesDirectoryWithAcl -Times 1 -Exactly
    }
    It "raises an UnauthorizedAccessException, and creates nothing, when the <Which> is a junction" -ForEach @(
        @{ Which = "parent folder"; Below = @("leaf") }
        @{ Which = "grandparent folder"; Below = @("child", "leaf") }
    ) {
        # The junction at Target leads to a folder elsewhere, holding the folders the path passes through
        $Elsewhere = Join-Path -Path $script:Folder.FullName -ChildPath "elsewhere"
        $null = New-Item -ItemType Directory -Path $Elsewhere
        If ($Below.Count -gt 1) { $null = New-Item -ItemType Directory -Path (Join-Path -Path $Elsewhere -ChildPath $Below[0]) }
        $null = cmd.exe /c mklink /J $script:Target $Elsewhere
        Try {
            { New-OZODirectoryWithSecurity -LiteralPath (Join-Path -Path $script:Target -ChildPath ($Below -join "\")) -Security (New-TestSecurity) } | Should -Throw -ExceptionType ([System.UnauthorizedAccessException]) -ExpectedMessage ("*'" + $script:Target + "' is a junction*")
            @(Get-ChildItem -LiteralPath $Elsewhere -Recurse -Force).Count | Should -Be ($Below.Count - 1)
            Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesDirectoryWithAcl -Times 0 -Exactly
        } Finally {
            [System.IO.Directory]::Delete($script:Target)
        }
    }
    It "raises an UnauthorizedAccessException when <Case> while it is being created" -ForEach @(
        @{ Case = "the folder becomes a junction"; Swap = "Leaf" }
        @{ Case = "the parent folder becomes a junction"; Swap = "Parent" }
    ) {
        # Target's parent is an ordinary folder before the call; the access control list read back matches, so only the reparse-point check can catch the swap
        $script:Parent = Join-Path -Path $script:Folder.FullName -ChildPath "parent"
        $null = New-Item -ItemType Directory -Path $script:Parent
        $script:Leaf = Join-Path -Path $script:Parent -ChildPath "leaf"
        $script:Moved = Join-Path -Path $script:Folder.FullName -ChildPath "moved"
        $script:Swap = $Swap
        $script:Wanted = New-TestSecurity -Owner $script:MySid
        Mock -ModuleName OZOFiles -CommandName Get-Acl -MockWith { $script:Wanted }
        Mock -ModuleName OZOFiles -CommandName New-OZOFilesDirectoryWithAcl -MockWith {
            If ($script:Swap -eq "Leaf") {
                # The folder appears as a junction to another folder
                $null = [System.IO.Directory]::CreateDirectory($script:Moved)
                $null = cmd.exe /c mklink /J $LiteralPath $script:Moved
            } Else {
                # The parent is moved away and replaced by a junction to it, and the folder is created through the junction
                [System.IO.Directory]::Move($script:Parent, $script:Moved)
                $null = cmd.exe /c mklink /J $script:Parent $script:Moved
                $null = [System.IO.Directory]::CreateDirectory($LiteralPath)
            }
        }
        Try {
            { New-OZODirectoryWithSecurity -LiteralPath $script:Leaf -Security $script:Wanted } | Should -Throw -ExceptionType ([System.UnauthorizedAccessException]) -ExpectedMessage "*became a junction*"
        } Finally {
            # Remove the junction itself, never what it leads to
            ForEach ($Junction in @($script:Leaf, $script:Parent)) {
                If ((Test-Path -LiteralPath $Junction) -and ([System.IO.File]::GetAttributes($Junction) -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { [System.IO.Directory]::Delete($Junction) }
            }
        }
    }
    It "raises an UnauthorizedAccessException when Security names no owner and the folder's owner is <Name>" -ForEach @(
        @{ Name = "another account"; Owner = "S-1-5-32-545" }
    ) {
        # The folder that appears has exactly the requested entries and protection, but another owner, which keeps the right to change them
        $script:Found = New-TestSecurity -Owner $Owner
        Mock -ModuleName OZOFiles -CommandName Get-Acl -MockWith { $script:Found }
        { New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security (New-TestSecurity) } | Should -Throw -ExceptionType ([System.UnauthorizedAccessException]) -ExpectedMessage "*doesn't match*"
    }
    It "accepts <Name> as the owner when Security names none" -ForEach @(
        @{ Name = "Administrators"; Owner = "S-1-5-32-544" }
        @{ Name = "SYSTEM"; Owner = "S-1-5-18" }
        @{ Name = "the account running it"; Owner = "Me" }
    ) {
        $script:Found = New-TestSecurity -Owner $(If ($Owner -eq "Me") { $script:MySid } Else { $Owner })
        Mock -ModuleName OZOFiles -CommandName Get-Acl -MockWith { $script:Found }
        (New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security (New-TestSecurity)).FullName | Should -Be $script:Target
    }
    It "accepts an owner that the account may assign, and checks it" {
        $null = New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security (New-TestSecurity -Owner $script:MySid)
        (Get-Acl -LiteralPath $script:Target).GetOwner([System.Security.Principal.SecurityIdentifier]).Value | Should -Be $script:MySid
    }
    It "raises an IOException and changes nothing when <Name> already exists at the path" -ForEach @(
        @{ Name = "a folder"; Kind = "Directory" }
        @{ Name = "a file"; Kind = "File" }
    ) {
        $null = New-Item -ItemType $Kind -Path $script:Target
        $Before = (Get-Acl -LiteralPath $script:Target).Sddl
        { New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security (New-TestSecurity) } | Should -Throw -ExceptionType ([System.IO.IOException]) -ExpectedMessage "*already exists*"
        (Get-Acl -LiteralPath $script:Target).Sddl | Should -Be $Before
        Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesDirectoryWithAcl -Times 0 -Exactly
    }
    It "raises an IOException for a junction whose target is gone, and leaves it alone" {
        $Gone = Join-Path -Path $script:Folder.FullName -ChildPath "gone"
        $null = New-Item -ItemType Directory -Path $Gone
        $null = cmd.exe /c mklink /J $script:Target $Gone
        [System.IO.Directory]::Delete($Gone)
        Try {
            { New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security (New-TestSecurity) } | Should -Throw -ExceptionType ([System.IO.IOException]) -ExpectedMessage "*already exists*"
            Test-Path -LiteralPath $Gone | Should -BeFalse
            ([System.IO.File]::GetAttributes($script:Target) -band [System.IO.FileAttributes]::ReparsePoint) | Should -Not -Be 0
        } Finally {
            [System.IO.Directory]::Delete($script:Target)
        }
    }
    It "raises an UnauthorizedAccessException when the folder that appears doesn't have the requested entries (another account won the race)" {
        # The wrapper is replaced by one that creates an ordinary folder, as if another account had created it between the check and the creation
        Mock -ModuleName OZOFiles -CommandName New-OZOFilesDirectoryWithAcl -MockWith { $null = Microsoft.PowerShell.Management\New-Item -ItemType Directory -Path $LiteralPath }
        { New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security (New-TestSecurity) } | Should -Throw -ExceptionType ([System.UnauthorizedAccessException]) -ExpectedMessage "*doesn't match*"
    }
    It "raises an UnauthorizedAccessException when the folder <Case>" -ForEach @(
        @{ Case = "has the entries but isn't protected"; Protected = $false; Owner = $null }
        @{ Case = "has the entries but another owner"; Protected = $true; Owner = "S-1-5-18" }
        @{ Case = "is protected and has the owner, but other entries"; Protected = $true; Owner = $null; Extra = "S-1-1-0" }
    ) {
        $Wanted = New-TestSecurity -Owner $script:MySid
        $script:Found = New-TestSecurity -Owner $Owner
        $script:Found.SetAccessRuleProtection($Protected, $false)
        If ($null -eq $Owner) { $script:Found.SetOwner([System.Security.Principal.SecurityIdentifier]::new($script:MySid)) }
        If ($null -ne (Get-Variable -Name Extra -ValueOnly -ErrorAction SilentlyContinue)) { $script:Found.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new([System.Security.Principal.SecurityIdentifier]::new($Extra), [System.Security.AccessControl.FileSystemRights]::Modify, [System.Security.AccessControl.AccessControlType]::Allow)) }
        Mock -ModuleName OZOFiles -CommandName Get-Acl -MockWith { $script:Found }
        { New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security $Wanted } | Should -Throw -ExceptionType ([System.UnauthorizedAccessException])
    }
    It "raises an UnauthorizedAccessException when the folder has the same accounts, protection and owner but <Case> (Contesta T04, T05)" -ForEach @(
        @{ Case = "different rights"; Rights = "Modify"; Inheritance = "ContainerInherit, ObjectInherit"; Propagation = "None" }
        @{ Case = "different inheritance"; Rights = "FullControl"; Inheritance = "None"; Propagation = "None" }
        @{ Case = "different propagation"; Rights = "FullControl"; Inheritance = "ContainerInherit, ObjectInherit"; Propagation = "NoPropagateInherit" }
    ) {
        $Wanted = New-TestSecurity -Owner $script:MySid
        $script:Found = [System.Security.AccessControl.DirectorySecurity]::new()
        $script:Found.SetAccessRuleProtection($true, $false)
        $script:Found.SetOwner([System.Security.Principal.SecurityIdentifier]::new($script:MySid))
        ForEach ($Sid in @($script:MySid, "S-1-5-18")) {
            $script:Found.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new([System.Security.Principal.SecurityIdentifier]::new($Sid), [System.Security.AccessControl.FileSystemRights]$Rights, [System.Security.AccessControl.InheritanceFlags]$Inheritance, [System.Security.AccessControl.PropagationFlags]$Propagation, [System.Security.AccessControl.AccessControlType]::Allow))
        }
        Mock -ModuleName OZOFiles -CommandName Get-Acl -MockWith { $script:Found }
        { New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security $Wanted } | Should -Throw -ExceptionType ([System.UnauthorizedAccessException]) -ExpectedMessage "*doesn't match*"
    }
    It "raises an IOException, and creates nothing over it, when a folder appears at the path after the first check (Contesta T06)" {
        # The reparse-point check runs between the first existence check and the creation; this double creates an ordinary folder there, as another account could
        Mock -ModuleName OZOFiles -CommandName Find-OZOFilesPathReparsePoint -MockWith { $null = [System.IO.Directory]::CreateDirectory($script:Target) }
        { New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security (New-TestSecurity) } | Should -Throw -ExceptionType ([System.IO.IOException]) -ExpectedMessage "*already exists*"
        Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesDirectoryWithAcl -Times 0 -Exactly
    }
    It "creates nothing and returns nothing with -WhatIf" {
        $Result = New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security (New-TestSecurity) -WhatIf
        $Result | Should -BeNullOrEmpty
        Test-Path -LiteralPath $script:Target | Should -BeFalse
        Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesDirectoryWithAcl -Times 0 -Exactly
    }
    It "raises the error, and creates nothing, when Security names Administrators as owner in a session that isn't elevated" {
        { New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security (New-OZOAdminOnlyDirectorySecurity) } | Should -Throw -ExceptionType ([System.IO.IOException])
        Test-Path -LiteralPath $script:Target | Should -BeFalse
    }
    It "takes brackets literally" {
        $Bracketed = Join-Path -Path $script:Folder.FullName -ChildPath "Lab [1]"
        $null = New-Item -ItemType Directory -Path (Join-Path -Path $script:Folder.FullName -ChildPath "Lab 1")
        (New-OZODirectoryWithSecurity -LiteralPath $Bracketed -Security (New-TestSecurity)).FullName | Should -Be $Bracketed
        Test-Path -LiteralPath $Bracketed -PathType Container | Should -BeTrue
    }
    It "resolves a relative path against the PowerShell location, not the process directory, and accepts a drive path" {
        $ProcessDir = New-OZOTestFolder
        $Saved = [System.Environment]::CurrentDirectory
        Push-Location -LiteralPath $script:Folder.FullName
        Try {
            [System.Environment]::CurrentDirectory = $ProcessDir.FullName
            (New-OZODirectoryWithSecurity -LiteralPath "relative" -Security (New-TestSecurity)).FullName | Should -Be (Join-Path -Path $script:Folder.FullName -ChildPath "relative")
            @(Get-ChildItem -LiteralPath $ProcessDir.FullName -Force).Count | Should -Be 0
        } Finally {
            [System.Environment]::CurrentDirectory = $Saved
            Pop-Location
        }
        (New-OZODirectoryWithSecurity -LiteralPath ("TestDrive:\" + $script:Folder.Name + "\drive") -Security (New-TestSecurity)).FullName | Should -Be (Join-Path -Path $script:Folder.FullName -ChildPath "drive")
    }
    It "raises an ArgumentException for a path outside the file system" {
        { New-OZODirectoryWithSecurity -LiteralPath "HKCU:\Software\OZOFilesNeverCreated" -Security (New-TestSecurity) } | Should -Throw -ExceptionType ([System.ArgumentException])
        Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesDirectoryWithAcl -Times 0 -Exactly
    }
    It "raises an ArgumentException for a provider path that reads as rooted, such as Cert:\ (Contesta T12)" {
        Import-Module -Name Microsoft.PowerShell.Security
        $null = Get-PSDrive -Name Cert -ErrorAction Stop
        { New-OZODirectoryWithSecurity -LiteralPath "Cert:\CurrentUser\OZOFilesNeverCreated" -Security (New-TestSecurity) } | Should -Throw -ExceptionType ([System.ArgumentException])
        Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesDirectoryWithAcl -Times 0 -Exactly
    }
    It "raises an ArgumentException for a device path written with forward slashes" {
        { New-OZODirectoryWithSecurity -LiteralPath ("//./" + ($script:Target -replace '\\', '/')) -Security (New-TestSecurity) } | Should -Throw -ExceptionType ([System.ArgumentException])
        Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesDirectoryWithAcl -Times 0 -Exactly
        Test-Path -LiteralPath $script:Target | Should -BeFalse
    }
    It "raises a PlatformNotSupportedException off Windows, and creates nothing" {
        Mock -ModuleName OZOFiles -CommandName Test-OZOFilesWindows -MockWith { $false }
        { New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security (New-TestSecurity) } | Should -Throw -ExceptionType ([System.PlatformNotSupportedException])
        Test-Path -LiteralPath $script:Target | Should -BeFalse
    }
}

Describe "New-OZODirectoryWithSecurity: owner of the nearest existing parent folder (PaulBlart, Prerequisites review e2170d0)" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
        $script:Folder = New-OZOTestFolder
        $script:Target = Join-Path -Path $script:Folder.FullName -ChildPath "new"
    }
    It "writes a warning naming the parent, its owner and what to do, and still creates the folder, when <Name> owns the parent" -ForEach @(
        @{ Name = "Users"; Owner = "S-1-5-32-545" }
        @{ Name = "Authenticated Users"; Owner = "S-1-5-11" }
        @{ Name = "an account that can't be translated"; Owner = "S-1-5-21-1-2-3-4242" }
    ) {
        $script:Owner = $Owner
        Mock -ModuleName OZOFiles -CommandName Get-OZOFilesOwnerSid -MockWith { $script:Owner }
        $Result = New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security (New-TestSecurity) -WarningVariable Warnings -WarningAction SilentlyContinue
        $Result.FullName | Should -Be $script:Target
        @($Warnings).Count | Should -Be 1
        $Text = [String]$Warnings[0]
        $Text | Should -BeLike ("*'" + $script:Folder.FullName + "'*")
        $Text | Should -BeLike ("*" + $Owner + "*")
        $Text | Should -BeLike ("*'" + $script:Target + "'*")
        $Text | Should -BeLike "*make Administrators the owner*"
        Should -Invoke -ModuleName OZOFiles -CommandName Get-OZOFilesOwnerSid -Times 1 -Exactly -ParameterFilter { $LiteralPath -eq $script:Folder.FullName }
    }
    It "names the owner's account as well as its SID when the SID translates" {
        Mock -ModuleName OZOFiles -CommandName Get-OZOFilesOwnerSid -MockWith { "S-1-5-32-545" }
        $Name = [System.Security.Principal.SecurityIdentifier]::new("S-1-5-32-545").Translate([System.Security.Principal.NTAccount]).Value
        $null = New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security (New-TestSecurity) -WarningVariable Warnings -WarningAction SilentlyContinue
        [String]$Warnings[0] | Should -BeLike ("*" + $Name + " (S-1-5-32-545)*")
    }
    It "writes no warning when <Name> owns the parent" -ForEach @(
        @{ Name = "Administrators"; Owner = "S-1-5-32-544" }
        @{ Name = "SYSTEM"; Owner = "S-1-5-18" }
        @{ Name = "TrustedInstaller (owner of C:\ and Program Files)"; Owner = "S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464" }
        @{ Name = "the account running it"; Owner = "Me" }
    ) {
        $script:Owner = $(If ($Owner -eq "Me") { $script:MySid } Else { $Owner })
        Mock -ModuleName OZOFiles -CommandName Get-OZOFilesOwnerSid -MockWith { $script:Owner }
        $null = New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security (New-TestSecurity) -WarningVariable Warnings -WarningAction SilentlyContinue
        @($Warnings).Count | Should -Be 0
        Should -Invoke -ModuleName OZOFiles -CommandName Get-OZOFilesOwnerSid -Times 1 -Exactly
    }
    It "reads the real owner of a parent the test account created, and writes no warning" {
        $null = New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security (New-TestSecurity) -WarningVariable Warnings -WarningAction SilentlyContinue
        @($Warnings).Count | Should -Be 0
        Test-Path -LiteralPath $script:Target -PathType Container | Should -BeTrue
    }
    It "with CreateParents, checks the owner of the nearest parent that exists, once" {
        Mock -ModuleName OZOFiles -CommandName Get-OZOFilesOwnerSid -MockWith { "S-1-5-32-545" }
        $Deep = Join-Path -Path $script:Target -ChildPath "child"
        $null = New-OZODirectoryWithSecurity -LiteralPath $Deep -Security (New-TestSecurity) -CreateParents -WarningVariable Warnings -WarningAction SilentlyContinue
        Should -Invoke -ModuleName OZOFiles -CommandName Get-OZOFilesOwnerSid -Times 1 -Exactly -ParameterFilter { $LiteralPath -eq $script:Folder.FullName }
        @($Warnings).Count | Should -Be 1
        [String]$Warnings[0] | Should -BeLike ("*'" + $Deep + "'*")
        Test-Path -LiteralPath $Deep -PathType Container | Should -BeTrue
    }
    It "writes a warning saying the owner can't be checked, and still creates the folder, when the owner can't be read" {
        Mock -ModuleName OZOFiles -CommandName Get-OZOFilesOwnerSid -MockWith { throw [System.UnauthorizedAccessException]::new("Attempted to perform an unauthorized operation.") }
        $Result = New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security (New-TestSecurity) -WarningVariable Warnings -WarningAction SilentlyContinue
        $Result.FullName | Should -Be $script:Target
        @($Warnings).Count | Should -Be 1
        [String]$Warnings[0] | Should -BeLike ("*owner of '" + $script:Folder.FullName + "' can't be read*unauthorized operation*")
    }
    It "checks the owner after refusing a parent that is a junction, so a link gets the error and no warning" {
        Mock -ModuleName OZOFiles -CommandName Find-OZOFilesPathReparsePoint -MockWith { $LiteralPath }
        Mock -ModuleName OZOFiles -CommandName Get-OZOFilesOwnerSid -MockWith { "S-1-5-32-545" }
        { New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security (New-TestSecurity) -WarningAction Stop } | Should -Throw -ExceptionType ([System.UnauthorizedAccessException]) -ExpectedMessage "*is a junction*"
        Should -Invoke -ModuleName OZOFiles -CommandName Get-OZOFilesOwnerSid -Times 0 -Exactly
    }
    It "stops before creating anything, with the owner warning and not the can't-be-read one, when the caller uses -WarningAction Stop" {
        Mock -ModuleName OZOFiles -CommandName Get-OZOFilesOwnerSid -MockWith { "S-1-5-32-545" }
        $Thrown = { New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security (New-TestSecurity) -WarningAction Stop } | Should -Throw -PassThru
        # The can't-be-read message quotes the warning it caught, so check both that the owner is named and that the message isn't that one
        $Thrown.Exception.Message | Should -BeLike ("*'" + $script:Folder.FullName + "' is owned by*")
        $Thrown.Exception.Message | Should -Not -BeLike "*can't be read*"
        Test-Path -LiteralPath $script:Target | Should -BeFalse
        Should -Invoke -ModuleName OZOFiles -CommandName New-OZOFilesDirectoryWithAcl -Times 0 -Exactly
    }
    It "uses the SID that Windows gives NT SERVICE\TrustedInstaller" {
        [System.Security.Principal.NTAccount]::new("NT SERVICE", "TrustedInstaller").Translate([System.Security.Principal.SecurityIdentifier]).Value | Should -Be "S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464"
        (Get-Content -LiteralPath $OZOTestPsm1Path -Raw) | Should -BeLike "*S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464*"
    }
    It "neither reads the owner nor warns with -WhatIf" {
        Mock -ModuleName OZOFiles -CommandName Get-OZOFilesOwnerSid -MockWith { "S-1-5-32-545" }
        $null = New-OZODirectoryWithSecurity -LiteralPath $script:Target -Security (New-TestSecurity) -WhatIf -WarningVariable Warnings -WarningAction SilentlyContinue
        @($Warnings).Count | Should -Be 0
        Should -Invoke -ModuleName OZOFiles -CommandName Get-OZOFilesOwnerSid -Times 0 -Exactly
    }
}

Describe "Get-OZOFilesOwnerSid (private; the owner read New-OZODirectoryWithSecurity warns from)" {
    BeforeEach {
        $script:Folder = New-OZOTestFolder
    }
    It "returns the owner of a folder as a SID string" {
        Invoke-OZOInModule -ScriptBlock { Param ($P) Get-OZOFilesOwnerSid -LiteralPath $P -ErrorAction Stop } -ArgumentList $script:Folder.FullName | Should -Be ((Get-Acl -LiteralPath $script:Folder.FullName).GetOwner([System.Security.Principal.SecurityIdentifier]).Value)
    }
    It "takes brackets literally" {
        $Bracketed = New-Item -ItemType Directory -Path (Join-Path -Path $script:Folder.FullName -ChildPath "Lab [1]")
        Invoke-OZOInModule -ScriptBlock { Param ($P) Get-OZOFilesOwnerSid -LiteralPath $P -ErrorAction Stop } -ArgumentList $Bracketed.FullName | Should -Be $script:MySid
    }
    It "raises the error as a terminating error when the folder doesn't exist" {
        { Invoke-OZOInModule -ScriptBlock { Param ($P) Get-OZOFilesOwnerSid -LiteralPath $P -ErrorAction Stop } -ArgumentList (Join-Path -Path $script:Folder.FullName -ChildPath "missing") } | Should -Throw -ExceptionType ([System.Management.Automation.ItemNotFoundException])
    }
    It "raises an InvalidOperationException when the security descriptor names no owner" {
        Mock -ModuleName OZOFiles -CommandName Get-Acl -MockWith { [System.Security.AccessControl.DirectorySecurity]::new() }
        { Invoke-OZOInModule -ScriptBlock { Param ($P) Get-OZOFilesOwnerSid -LiteralPath $P -ErrorAction Stop } -ArgumentList $script:Folder.FullName } | Should -Throw -ExceptionType ([System.InvalidOperationException]) -ExpectedMessage "*no owner*"
    }
}

Describe "Test-OZOFilesEntry (private; the existence check New-OZODirectoryWithSecurity relies on)" {
    BeforeEach {
        $script:Folder = New-OZOTestFolder
    }
    It "returns True for an existing folder, and False when nothing is there" {
        Invoke-OZOInModule -ScriptBlock { Param ($P) Test-OZOFilesEntry -LiteralPath $P -ErrorAction Stop } -ArgumentList $script:Folder.FullName | Should -BeTrue
        Invoke-OZOInModule -ScriptBlock { Param ($P) Test-OZOFilesEntry -LiteralPath $P -ErrorAction Stop } -ArgumentList (Join-Path -Path $script:Folder.FullName -ChildPath "missing") | Should -BeFalse
    }
    It "raises an UnauthorizedAccessException, not False, when the entry's attributes can't be read (Contesta T11)" {
        # Deny this account ReadAttributes on the entry and ListDirectory on its parent; .NET falls back to listing the parent when GetFileAttributesEx is denied, so both are needed (verified unelevated on 5.1 and 7)
        $Locked = New-Item -ItemType Directory -Path (Join-Path -Path $script:Folder.FullName -ChildPath "locked")
        $Me = [System.Security.Principal.WindowsIdentity]::GetCurrent().User
        $DenyAttributes = [System.Security.AccessControl.FileSystemAccessRule]::new($Me, [System.Security.AccessControl.FileSystemRights]::ReadAttributes, [System.Security.AccessControl.AccessControlType]::Deny)
        $DenyList = [System.Security.AccessControl.FileSystemAccessRule]::new($Me, [System.Security.AccessControl.FileSystemRights]::ListDirectory, [System.Security.AccessControl.AccessControlType]::Deny)
        $Acl = Get-Acl -LiteralPath $Locked.FullName
        $Acl.AddAccessRule($DenyAttributes)
        Set-Acl -LiteralPath $Locked.FullName -AclObject $Acl
        $Acl = Get-Acl -LiteralPath $script:Folder.FullName
        $Acl.AddAccessRule($DenyList)
        Set-Acl -LiteralPath $script:Folder.FullName -AclObject $Acl
        Try {
            { Invoke-OZOInModule -ScriptBlock { Param ($P) Test-OZOFilesEntry -LiteralPath $P -ErrorAction Stop } -ArgumentList $Locked.FullName } | Should -Throw -ExceptionType ([System.UnauthorizedAccessException])
        } Finally {
            # Restore both access control lists, parent first, so that Pester can remove TestDrive
            $Acl = Get-Acl -LiteralPath $script:Folder.FullName
            $null = $Acl.RemoveAccessRule($DenyList)
            Set-Acl -LiteralPath $script:Folder.FullName -AclObject $Acl
            $Acl = Get-Acl -LiteralPath $Locked.FullName
            $null = $Acl.RemoveAccessRule($DenyAttributes)
            Set-Acl -LiteralPath $Locked.FullName -AclObject $Acl
        }
    }
}
