BeforeAll {
    # Load the module under test
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Import-OZOFilesUnderTest.ps1")

    Function New-TestRule {
        # Returns a file-system access rule for a SID
        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper that builds an access rule in memory; it changes nothing on the system.')]
        Param ([String]$Sid, [String]$Rights = "FullControl", [String]$Type = "Allow")
        [System.Security.AccessControl.FileSystemAccessRule]::new([System.Security.Principal.SecurityIdentifier]::new($Sid), [System.Security.AccessControl.FileSystemRights]$Rights, [System.Security.AccessControl.InheritanceFlags]"ContainerInherit, ObjectInherit", [System.Security.AccessControl.PropagationFlags]::None, [System.Security.AccessControl.AccessControlType]$Type)
    }
    Function New-TestSecurity {
        # Returns a DirectorySecurity with the given rules, protected or not
        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper that builds an access control list in memory; it changes nothing on the system.')]
        Param ([Boolean]$Protected, [Object[]]$Rules = @())
        $Security = [System.Security.AccessControl.DirectorySecurity]::new()
        $Security.SetAccessRuleProtection($Protected, $false)
        ForEach ($Rule in $Rules) { $Security.AddAccessRule($Rule) }
        return $Security
    }
}

Describe "New-OZOAdminOnlyDirectorySecurity" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
        $script:Security = New-OZOAdminOnlyDirectorySecurity
    }
    It "returns a DirectorySecurity" {
        $script:Security | Should -BeOfType ([System.Security.AccessControl.DirectorySecurity])
    }
    It "makes Administrators the owner" {
        $script:Security.GetOwner([System.Security.Principal.SecurityIdentifier]).Value | Should -Be "S-1-5-32-544"
    }
    It "blocks inheritance from the parent" {
        $script:Security.AreAccessRulesProtected | Should -BeTrue
    }
    It "gives exactly Administrators and SYSTEM full control of the folder, subfolders and files" {
        $Rules = @($script:Security.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]))
        $Rules.Count | Should -Be 2
        @($Rules | ForEach-Object { $_.IdentityReference.Value } | Sort-Object) | Should -Be @("S-1-5-18", "S-1-5-32-544")
        ForEach ($Rule in $Rules) {
            $Rule.FileSystemRights | Should -Be ([System.Security.AccessControl.FileSystemRights]::FullControl)
            $Rule.InheritanceFlags | Should -Be ([System.Security.AccessControl.InheritanceFlags]"ContainerInherit, ObjectInherit")
            $Rule.PropagationFlags | Should -Be ([System.Security.AccessControl.PropagationFlags]::None)
            $Rule.AccessControlType | Should -Be ([System.Security.AccessControl.AccessControlType]::Allow)
            $Rule.IsInherited | Should -BeFalse
        }
    }
    It "returns a new object each time, so changing one doesn't change the next" {
        $script:Security.AddAccessRule((New-TestRule -Sid "S-1-1-0"))
        @((New-OZOAdminOnlyDirectorySecurity).GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier])).Count | Should -Be 2
    }
    It "passes Test-OZOAdminOnlyAcl" {
        Test-OZOAdminOnlyAcl -AclObject $script:Security | Should -BeTrue
    }
    It "raises a PlatformNotSupportedException off Windows" {
        Mock -ModuleName OZOFiles -CommandName Test-OZOFilesWindows -MockWith { $false }
        { New-OZOAdminOnlyDirectorySecurity } | Should -Throw -ExceptionType ([System.PlatformNotSupportedException])
    }
}

Describe "Test-OZOAdminOnlyAcl" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
        $script:AdminRules = @((New-TestRule -Sid "S-1-5-32-544"), (New-TestRule -Sid "S-1-5-18"))
    }
    It "returns True for a protected list with only Administrators and SYSTEM" {
        Test-OZOAdminOnlyAcl -AclObject (New-TestSecurity -Protected $true -Rules $script:AdminRules) | Should -BeTrue
    }
    It "returns False for the same entries when inheritance isn't blocked" {
        Test-OZOAdminOnlyAcl -AclObject (New-TestSecurity -Protected $false -Rules $script:AdminRules) | Should -BeFalse
    }
    It "returns False when another account has an <Type> entry" -ForEach @(
        @{ Type = "Allow"; Sid = "S-1-5-32-545"; Rights = "ReadAndExecute" }
        @{ Type = "Deny"; Sid = "S-1-1-0"; Rights = "Write" }
        @{ Type = "Allow"; Sid = "S-1-3-0"; Rights = "FullControl" }
    ) {
        Test-OZOAdminOnlyAcl -AclObject (New-TestSecurity -Protected $true -Rules ($script:AdminRules + @(New-TestRule -Sid $Sid -Rights $Rights -Type $Type))) | Should -BeFalse
    }
    It "ignores the owner by default, and with RequireAdminOwner returns <Expected> when the owner is <Name>" -ForEach @(
        @{ Name = "Users"; Owner = "S-1-5-32-545"; Expected = $false }
        @{ Name = "not named"; Owner = $null; Expected = $false }
        @{ Name = "Administrators"; Owner = "S-1-5-32-544"; Expected = $true }
        @{ Name = "SYSTEM"; Owner = "S-1-5-18"; Expected = $true }
    ) {
        $Security = New-TestSecurity -Protected $true -Rules $script:AdminRules
        If ($null -ne $Owner) { $Security.SetOwner([System.Security.Principal.SecurityIdentifier]::new($Owner)) }
        Test-OZOAdminOnlyAcl -AclObject $Security | Should -BeTrue
        Test-OZOAdminOnlyAcl -AclObject $Security -RequireAdminOwner | Should -Be $Expected
    }
    It "returns False with RequireAdminOwner when the owner is Administrators but another account has an entry" {
        $Security = New-TestSecurity -Protected $true -Rules ($script:AdminRules + @(New-TestRule -Sid "S-1-5-32-545"))
        $Security.SetOwner([System.Security.Principal.SecurityIdentifier]::new("S-1-5-32-544"))
        Test-OZOAdminOnlyAcl -AclObject $Security -RequireAdminOwner | Should -BeFalse
    }
    It "returns True for a protected list with only SYSTEM, or with no entries at all" {
        Test-OZOAdminOnlyAcl -AclObject (New-TestSecurity -Protected $true -Rules @(New-TestRule -Sid "S-1-5-18")) | Should -BeTrue
        Test-OZOAdminOnlyAcl -AclObject (New-TestSecurity -Protected $true) | Should -BeTrue
    }
    It "checks inherited entries too: False with an inherited entry for another account, True with inherited Administrators and SYSTEM only (Contesta T23)" {
        $Security = [System.Security.AccessControl.DirectorySecurity]::new()
        $Security.SetSecurityDescriptorSddlForm("D:P(A;OICIID;FA;;;BA)(A;OICIID;FA;;;SY)(A;OICIID;0x1301bf;;;BU)", [System.Security.AccessControl.AccessControlSections]::Access)
        @($Security.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]) | Where-Object { $_.IsInherited }).Count | Should -Be 3 -Because "the test needs entries marked as inherited"
        Test-OZOAdminOnlyAcl -AclObject $Security | Should -BeFalse
        $Security.SetSecurityDescriptorSddlForm("D:P(A;OICIID;FA;;;BA)(A;OICIID;FA;;;SY)", [System.Security.AccessControl.AccessControlSections]::Access)
        Test-OZOAdminOnlyAcl -AclObject $Security | Should -BeTrue
    }
    It "doesn't look at the owner" {
        $Security = New-TestSecurity -Protected $true -Rules $script:AdminRules
        $Security.SetOwner([System.Security.Principal.SecurityIdentifier]::new("S-1-5-32-545"))
        Test-OZOAdminOnlyAcl -AclObject $Security | Should -BeTrue
    }
    It "returns False for a real folder that inherits its permissions" {
        Get-Acl -LiteralPath (New-OZOTestFolder).FullName | Test-OZOAdminOnlyAcl | Should -BeFalse
    }
    It "returns one result for each piped list, in order" {
        $Lists = @((New-TestSecurity -Protected $false -Rules $script:AdminRules), (New-OZOAdminOnlyDirectorySecurity), (New-TestSecurity -Protected $true -Rules @(New-TestRule -Sid "S-1-1-0")))
        @($Lists | Test-OZOAdminOnlyAcl) | Should -Be @($false, $true, $false)
    }
    It "raises a PlatformNotSupportedException off Windows" {
        Mock -ModuleName OZOFiles -CommandName Test-OZOFilesWindows -MockWith { $false }
        { Test-OZOAdminOnlyAcl -AclObject (New-TestSecurity -Protected $true) } | Should -Throw -ExceptionType ([System.PlatformNotSupportedException])
    }
}
