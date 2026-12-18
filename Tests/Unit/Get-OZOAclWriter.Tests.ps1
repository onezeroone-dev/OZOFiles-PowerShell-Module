BeforeAll {
    # Load the module under test
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Import-OZOFilesUnderTest.ps1")
    $script:MySid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    # The broad groups Installer-Customizer checks: Users, Authenticated Users, Everyone and INTERACTIVE
    $script:BroadSids = @("S-1-5-32-545", "S-1-5-11", "S-1-1-0", "S-1-5-4")

    Function New-TestRule {
        # Returns a file-system access rule (.NET refuses generic rights here; use New-TestSddlSecurity for those)
        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper that builds an access rule in memory; it changes nothing on the system.')]
        Param ([String]$Sid, [String]$Rights = "Modify", [String]$Type = "Allow", [String]$Propagation = "None")
        [System.Security.AccessControl.FileSystemAccessRule]::new([System.Security.Principal.SecurityIdentifier]::new($Sid), [System.Security.AccessControl.FileSystemRights]$Rights, [System.Security.AccessControl.InheritanceFlags]"ContainerInherit, ObjectInherit", [System.Security.AccessControl.PropagationFlags]$Propagation, [System.Security.AccessControl.AccessControlType]$Type)
    }
    Function New-TestSecurity {
        # Returns a protected DirectorySecurity with the given rules
        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper that builds an access control list in memory; it changes nothing on the system.')]
        Param ([Object[]]$Rules = @())
        $Security = [System.Security.AccessControl.DirectorySecurity]::new()
        $Security.SetAccessRuleProtection($true, $false)
        ForEach ($Rule in $Rules) { $Security.AddAccessRule($Rule) }
        return $Security
    }
    Function New-TestSddlSecurity {
        # Returns a DirectorySecurity from an SDDL access list, which can hold generic rights as real access control lists do
        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper that builds an access control list in memory; it changes nothing on the system.')]
        Param ([String]$Sddl)
        $Security = [System.Security.AccessControl.DirectorySecurity]::new()
        $Security.SetSecurityDescriptorSddlForm($Sddl, [System.Security.AccessControl.AccessControlSections]::Access)
        return $Security
    }
    Function Get-TestName {
        # Returns the account name Windows gives a SID, in the system's language
        Param ([String]$Sid)
        [System.Security.Principal.SecurityIdentifier]::new($Sid).Translate([System.Security.Principal.NTAccount]).Value
    }
}

Describe "Get-OZOAclWriter" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
    }
    It "returns an OZOAclWriter object with the SID and translated name of an account that can modify" {
        $Result = @(Get-OZOAclWriter -AclObject (New-TestSecurity -Rules @(New-TestRule -Sid "S-1-5-32-545")))
        $Result.Count | Should -Be 1
        $Result[0].PSObject.TypeNames | Should -Contain "OZOAclWriter"
        @($Result[0].PSObject.Properties.Name) | Should -Be @("Sid", "Name")
        $Result[0].Sid | Should -Be "S-1-5-32-545"
        $Result[0].Name | Should -Be (Get-TestName -Sid "S-1-5-32-545")
    }
    It "counts <Rights> as writing" -ForEach @(
        @{ Rights = "WriteData" }
        @{ Rights = "AppendData" }
        @{ Rights = "WriteExtendedAttributes" }
        @{ Rights = "DeleteSubdirectoriesAndFiles" }
        @{ Rights = "WriteAttributes" }
        @{ Rights = "Delete" }
        @{ Rights = "ChangePermissions" }
        @{ Rights = "TakeOwnership" }
    ) {
        @(Get-OZOAclWriter -AclObject (New-TestSecurity -Rules @(New-TestRule -Sid "S-1-1-0" -Rights $Rights))).Sid | Should -Be @("S-1-1-0")
    }
    It "counts generic <Name> as writing, as read from a real access control list" -ForEach @(
        @{ Name = "GENERIC_ALL"; Code = "GA"; Bit = 268435456 }
        @{ Name = "GENERIC_WRITE"; Code = "GW"; Bit = 1073741824 }
    ) {
        $Security = New-TestSddlSecurity -Sddl ("D:P(A;OICI;" + $Code + ";;;WD)")
        @($Security.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]))[0].FileSystemRights | Should -Be $Bit -Because "the test needs the raw generic bit"
        @(Get-OZOAclWriter -AclObject $Security).Sid | Should -Be @("S-1-1-0")
    }
    It "doesn't count <Rights> as writing" -ForEach @(
        @{ Rights = "ReadAndExecute" }
        @{ Rights = "ReadAttributes, ReadExtendedAttributes, ReadPermissions, Synchronize" }
    ) {
        @(Get-OZOAclWriter -AclObject (New-TestSecurity -Rules @(New-TestRule -Sid "S-1-1-0" -Rights $Rights))).Count | Should -Be 0
    }
    It "counts an inherited entry, without relying on the owner (Contesta T39)" {
        $Security = New-TestSddlSecurity -Sddl "D:P(A;OICIID;0x1301bf;;;BU)"
        @($Security.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]))[0].IsInherited | Should -BeTrue -Because "the test needs an entry marked as inherited"
        $Security.GetOwner([System.Security.Principal.SecurityIdentifier]) | Should -BeNullOrEmpty -Because "an owner would be returned anyway"
        @(Get-OZOAclWriter -AclObject $Security).Sid | Should -Be @("S-1-5-32-545")
    }
    It "ignores Deny entries" {
        @(Get-OZOAclWriter -AclObject (New-TestSecurity -Rules @(New-TestRule -Sid "S-1-5-32-545" -Rights "FullControl" -Type "Deny"))).Count | Should -Be 0
    }
    It "never returns Administrators, SYSTEM, CREATOR OWNER or OWNER RIGHTS, even when they are in IdentityFilter" {
        $Security = New-TestSecurity -Rules @(@("S-1-5-32-544", "S-1-5-18", "S-1-3-0", "S-1-3-4") | ForEach-Object { New-TestRule -Sid $_ -Rights "FullControl" })
        @(Get-OZOAclWriter -AclObject $Security).Count | Should -Be 0
        @(Get-OZOAclWriter -AclObject $Security -IdentityFilter "S-1-5-32-544", "S-1-5-18").Count | Should -Be 0
    }
    It "returns each account once, in the order of the entries as Windows keeps them" {
        $Security = New-TestSecurity -Rules @((New-TestRule -Sid "S-1-5-32-545" -Rights "WriteData"), (New-TestRule -Sid "S-1-1-0"), (New-TestRule -Sid "S-1-5-32-545" -Rights "Delete" -Propagation "InheritOnly"))
        $Expected = @(@($Security.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]) | ForEach-Object { $_.IdentityReference.Value }) | Select-Object -Unique)
        $Expected.Count | Should -Be 2
        @(Get-OZOAclWriter -AclObject $Security).Sid | Should -Be $Expected
    }
    It "returns only the SIDs in IdentityFilter" {
        $Security = New-TestSecurity -Rules @((New-TestRule -Sid "S-1-5-32-545"), (New-TestRule -Sid $script:MySid), (New-TestRule -Sid "S-1-1-0"))
        @(Get-OZOAclWriter -AclObject $Security -IdentityFilter $script:BroadSids).Sid | Sort-Object | Should -Be (@("S-1-5-32-545", "S-1-1-0") | Sort-Object)
    }
    It "refuses an IdentityFilter entry that isn't a SID" {
        { Get-OZOAclWriter -AclObject (New-TestSecurity) -IdentityFilter "Users" } | Should -Throw -ExceptionType ([System.Management.Automation.ParameterBindingException])
    }
    It "counts inherit-only entries, unless ExcludeInheritOnly is used" {
        $Security = New-TestSecurity -Rules @(New-TestRule -Sid "S-1-5-11" -Propagation "InheritOnly")
        @(Get-OZOAclWriter -AclObject $Security).Sid | Should -Be @("S-1-5-11")
        @(Get-OZOAclWriter -AclObject $Security -ExcludeInheritOnly).Count | Should -Be 0
    }
    It "uses Right instead of the default rights" {
        $Narrow = [System.Security.AccessControl.FileSystemRights]"WriteData, AppendData, ChangePermissions, TakeOwnership"
        @(Get-OZOAclWriter -AclObject (New-TestSecurity -Rules @(New-TestRule -Sid "S-1-1-0" -Rights "Delete")) -Right $Narrow).Count | Should -Be 0
        @(Get-OZOAclWriter -AclObject (New-TestSecurity -Rules @(New-TestRule -Sid "S-1-1-0" -Rights "AppendData")) -Right $Narrow).Sid | Should -Be @("S-1-1-0")
        @(Get-OZOAclWriter -AclObject (New-TestSddlSecurity -Sddl "D:P(A;OICI;GW;;;WD)") -Right "Delete").Count | Should -Be 0
    }
    It "reproduces Installer-Customizer's result with IdentityFilter, ExcludeInheritOnly and Right" {
        # Users can modify; CREATOR OWNER has generic full control of new items; Authenticated Users can modify new items only; Everyone can read; this account can modify
        $Security = New-TestSddlSecurity -Sddl ("D:P(A;OICI;0x1301bf;;;BU)(A;OICIIO;GA;;;CO)(A;OICIIO;0x1301bf;;;AU)(A;OICI;0x1200a9;;;WD)(A;OICI;0x1301bf;;;" + $script:MySid + ")")
        @(Get-OZOAclWriter -AclObject $Security).Sid | Sort-Object | Should -Be (@("S-1-5-32-545", "S-1-5-11", $script:MySid) | Sort-Object)
        @(Get-OZOAclWriter -AclObject $Security -IdentityFilter $script:BroadSids -ExcludeInheritOnly -Right "WriteData, AppendData, ChangePermissions, TakeOwnership").Sid | Should -Be @("S-1-5-32-545")
    }
    It "returns an owner that isn't Administrators or SYSTEM, although no entry lets it write, because it can change the permissions" {
        $Security = New-TestSecurity -Rules @((New-TestRule -Sid "S-1-5-32-544" -Rights "FullControl"), (New-TestRule -Sid "S-1-5-18" -Rights "FullControl"))
        $Security.SetOwner([System.Security.Principal.SecurityIdentifier]::new("S-1-5-32-545"))
        $Result = @(Get-OZOAclWriter -AclObject $Security)
        $Result.Sid | Should -Be @("S-1-5-32-545")
        $Result[0].Name | Should -Be (Get-TestName -Sid "S-1-5-32-545")
        $Result[0].PSObject.TypeNames | Should -Contain "OZOAclWriter"
    }
    It "doesn't return an owner that is <Name>" -ForEach @(
        @{ Name = "Administrators"; Owner = "S-1-5-32-544" }
        @{ Name = "SYSTEM"; Owner = "S-1-5-18" }
    ) {
        $Security = New-TestSecurity
        $Security.SetOwner([System.Security.Principal.SecurityIdentifier]::new($Owner))
        @(Get-OZOAclWriter -AclObject $Security).Count | Should -Be 0
    }
    It "returns the owner once, in the place of its own entry, when an entry already lets it write" {
        $Security = New-TestSecurity -Rules @((New-TestRule -Sid "S-1-5-32-545"), (New-TestRule -Sid "S-1-1-0"))
        $Security.SetOwner([System.Security.Principal.SecurityIdentifier]::new("S-1-5-32-545"))
        $Expected = @(@($Security.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]) | ForEach-Object { $_.IdentityReference.Value }) | Select-Object -Unique)
        @(Get-OZOAclWriter -AclObject $Security).Sid | Should -Be $Expected
    }
    It "returns the owner only if it is in IdentityFilter" {
        $Security = New-TestSecurity
        $Security.SetOwner([System.Security.Principal.SecurityIdentifier]::new($script:MySid))
        @(Get-OZOAclWriter -AclObject $Security -IdentityFilter $script:BroadSids).Count | Should -Be 0
        @(Get-OZOAclWriter -AclObject $Security -IdentityFilter $script:MySid).Sid | Should -Be @($script:MySid)
    }
    It "counts the owner's implicit right only when Right includes ChangePermissions" {
        $Security = New-TestSecurity
        $Security.SetOwner([System.Security.Principal.SecurityIdentifier]::new("S-1-5-32-545"))
        @(Get-OZOAclWriter -AclObject $Security -Right "WriteData, AppendData, ChangePermissions, TakeOwnership").Sid | Should -Be @("S-1-5-32-545")
        @(Get-OZOAclWriter -AclObject $Security -Right "Delete").Count | Should -Be 0
    }
    It "gives the owner only the rights of OWNER RIGHTS entries, when one applies to the item: <Case>" -ForEach @(
        @{ Case = "read only, not returned"; Sddl = "D:P(A;OICI;0x1200a9;;;OW)"; Expected = @(); Exclude = $false }
        @{ Case = "Modify, returned"; Sddl = "D:P(A;OICI;0x1301bf;;;OW)"; Expected = @("S-1-5-32-545"); Exclude = $false }
        @{ Case = "Deny only, not returned"; Sddl = "D:P(D;OICI;0x1301bf;;;OW)"; Expected = @(); Exclude = $false }
        @{ Case = "inherit-only Modify doesn't remove the implicit right, returned"; Sddl = "D:P(A;OICIIO;0x1200a9;;;OW)"; Expected = @("S-1-5-32-545"); Exclude = $true }
        @{ Case = "read only plus inherit-only Modify, returned unless ExcludeInheritOnly"; Sddl = "D:P(A;OICI;0x1200a9;;;OW)(A;OICIIO;0x1301bf;;;OW)"; Expected = @("S-1-5-32-545"); Exclude = $false }
        @{ Case = "read only plus inherit-only Modify, with ExcludeInheritOnly, not returned"; Sddl = "D:P(A;OICI;0x1200a9;;;OW)(A;OICIIO;0x1301bf;;;OW)"; Expected = @(); Exclude = $true }
    ) {
        $Security = New-TestSddlSecurity -Sddl $Sddl
        $Security.SetOwner([System.Security.Principal.SecurityIdentifier]::new("S-1-5-32-545"))
        @(Get-OZOAclWriter -AclObject $Security -ExcludeInheritOnly:$Exclude | ForEach-Object { $_.Sid }) | Should -Be $Expected
    }
    It "reads the owner from a path" {
        # A TestDrive folder is owned by this account; a protected list without this account's entry leaves only the owner's implicit right
        $script:Found = New-TestSecurity -Rules @(New-TestRule -Sid "S-1-5-18" -Rights "FullControl")
        $script:Found.SetOwner([System.Security.Principal.SecurityIdentifier]::new($script:MySid))
        Mock -ModuleName OZOFiles -CommandName Get-Acl -MockWith { $script:Found }
        @(Get-OZOAclWriter -LiteralPath (New-OZOTestFolder).FullName).Sid | Should -Be @($script:MySid)
    }
    It "returns the SID as the name when it can't be translated" {
        $Unknown = "S-1-5-21-1-2-3-4999"
        (Get-OZOAclWriter -AclObject (New-TestSecurity -Rules @(New-TestRule -Sid $Unknown))).Name | Should -Be $Unknown
    }
    It "reads a path's access control list, inherited entries included" {
        # A TestDrive folder inherits this account's full control from the temporary folder
        $Folder = New-OZOTestFolder
        @(Get-OZOAclWriter -LiteralPath $Folder.FullName).Sid | Should -Contain $script:MySid
        @(Get-OZOAclWriter -LiteralPath ("TestDrive:\" + $Folder.Name)).Sid | Should -Contain $script:MySid
    }
    It "takes brackets literally, and accepts piped paths and Get-Item objects" {
        $Parent = New-OZOTestFolder
        $Bracketed = New-Item -ItemType Directory -Path (Join-Path -Path $Parent.FullName -ChildPath "w[1]")
        @(Get-OZOAclWriter -LiteralPath $Bracketed.FullName).Sid | Should -Contain $script:MySid
        @($Bracketed.FullName | Get-OZOAclWriter).Sid | Should -Contain $script:MySid
        @(Get-Item -LiteralPath $Bracketed.FullName | Get-OZOAclWriter).Sid | Should -Contain $script:MySid
    }
    It "raises an error for a path that doesn't exist" {
        { Get-OZOAclWriter -LiteralPath (Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "missing") } | Should -Throw -ExceptionType ([System.Management.Automation.ItemNotFoundException])
    }
    It "raises the error when the access control list can't be read" {
        Mock -ModuleName OZOFiles -CommandName Get-Acl -MockWith { throw [System.UnauthorizedAccessException]::new("Access denied (test)") }
        { Get-OZOAclWriter -LiteralPath (New-OZOTestFolder).FullName } | Should -Throw -ExceptionType ([System.UnauthorizedAccessException])
    }
    It "raises a PlatformNotSupportedException off Windows" {
        Mock -ModuleName OZOFiles -CommandName Test-OZOFilesWindows -MockWith { $false }
        { Get-OZOAclWriter -AclObject (New-TestSecurity) } | Should -Throw -ExceptionType ([System.PlatformNotSupportedException])
    }
}
