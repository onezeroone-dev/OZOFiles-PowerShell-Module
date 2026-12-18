BeforeAll {
    # Load the module under test
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Import-OZOFilesUnderTest.ps1")

    Function New-TestJunction {
        # Creates a junction with mklink (no elevation needed; New-Item on 5.1 fails for targets with brackets), records it for removal, and returns its path
        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper that creates junctions only under the TestDrive: drive; AfterEach removes them.')]
        Param ([String]$Link, [String]$Target)
        $null = cmd.exe /c mklink /J $Link $Target
        If ($LASTEXITCODE -ne 0) { throw ("mklink failed for " + $Link) }
        $script:Junctions.Add($Link)
        return $Link
    }
}

Describe "Get-OZOReparsePoint" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
        $script:Junctions = [System.Collections.Generic.List[String]]::new()
        $script:Root = New-OZOTestFolder
        $script:Target = New-Item -ItemType Directory -Path (Join-Path -Path $script:Root.FullName -ChildPath "target")
        $null = New-Item -ItemType Directory -Path (Join-Path -Path $script:Target.FullName -ChildPath "inside")
    }
    AfterEach {
        # Remove the junctions themselves, newest first, so that cleaning TestDrive never follows one (Windows PowerShell 5.1 can)
        For ($Index = $script:Junctions.Count - 1; $Index -ge 0; $Index--) {
            If ((Test-Path -LiteralPath $script:Junctions[$Index]) -eq $true -or [System.IO.Directory]::Exists($script:Junctions[$Index]) -eq $true) { [System.IO.Directory]::Delete($script:Junctions[$Index]) }
        }
    }
    It "returns nothing for an ordinary folder or file" {
        @(Get-OZOReparsePoint -LiteralPath $script:Target.FullName).Count | Should -Be 0
        $File = Join-Path -Path $script:Target.FullName -ChildPath "file.txt"
        Set-Content -LiteralPath $File -Value "x"
        @(Get-OZOReparsePoint -LiteralPath $File -Ancestors -Recurse).Count | Should -Be 0
    }
    It "returns the full path of a junction, without a trailing separator" {
        $Link = New-TestJunction -Link (Join-Path -Path $script:Root.FullName -ChildPath "link") -Target $script:Target.FullName
        @(Get-OZOReparsePoint -LiteralPath ($Link + "\")) | Should -Be @($Link)
    }
    It "doesn't check the parents without Ancestors" {
        $Link = New-TestJunction -Link (Join-Path -Path $script:Root.FullName -ChildPath "link") -Target $script:Target.FullName
        @(Get-OZOReparsePoint -LiteralPath (Join-Path -Path $Link -ChildPath "inside")).Count | Should -Be 0
    }
    It "returns each parent that is a junction with Ancestors, nearest first, reading the path's text" {
        $Second = New-Item -ItemType Directory -Path (Join-Path -Path $script:Root.FullName -ChildPath "second")
        $null = New-Item -ItemType Directory -Path (Join-Path -Path $Second.FullName -ChildPath "leaf")
        $Outer = New-TestJunction -Link (Join-Path -Path $script:Root.FullName -ChildPath "outer") -Target $script:Target.FullName
        $Inner = New-TestJunction -Link (Join-Path -Path $script:Target.FullName -ChildPath "inner") -Target $Second.FullName
        $Through = Join-Path -Path $Outer -ChildPath "inner\leaf"
        @(Get-OZOReparsePoint -LiteralPath $Through -Ancestors) | Should -Be @((Join-Path -Path $Outer -ChildPath "inner"), $Outer)
        $Inner | Should -Not -BeNullOrEmpty
    }
    It "returns every junction under a folder with Recurse, hidden folders included, without entering any" {
        $Deep = New-Item -ItemType Directory -Path (Join-Path -Path $script:Root.FullName -ChildPath "tree\a\b")
        $Hidden = New-Item -ItemType Directory -Path (Join-Path -Path $script:Root.FullName -ChildPath "tree\hidden")
        $Hidden.Attributes = $Hidden.Attributes -bor [System.IO.FileAttributes]::Hidden
        $Tree = Join-Path -Path $script:Root.FullName -ChildPath "tree"
        $InTarget = New-TestJunction -Link (Join-Path -Path $script:Target.FullName -ChildPath "intarget") -Target $script:Root.FullName
        $Top = New-TestJunction -Link (Join-Path -Path $Tree -ChildPath "top") -Target $script:Target.FullName
        $Low = New-TestJunction -Link (Join-Path -Path $Deep.FullName -ChildPath "low") -Target $script:Target.FullName
        $InHidden = New-TestJunction -Link (Join-Path -Path $Hidden.FullName -ChildPath "inhidden") -Target $script:Target.FullName
        $Loop = New-TestJunction -Link (Join-Path -Path $Deep.FullName -ChildPath "loop") -Target $Tree
        $Found = @(Get-OZOReparsePoint -LiteralPath $Tree -Recurse | Sort-Object)
        $Found | Should -Be (@($Top, $Low, $InHidden, $Loop) | Sort-Object)
        $Found | Should -Not -Contain $InTarget
    }
    It "doesn't enter the item itself with Recurse when it is a junction" {
        $null = New-TestJunction -Link (Join-Path -Path $script:Target.FullName -ChildPath "nested") -Target (Join-Path -Path $script:Target.FullName -ChildPath "inside")
        $Link = New-TestJunction -Link (Join-Path -Path $script:Root.FullName -ChildPath "link") -Target $script:Target.FullName
        @(Get-OZOReparsePoint -LiteralPath $Link -Recurse) | Should -Be @($Link)
    }
    It "returns the item, then its parents, then what is under it, and Select-Object -First 1 stops at the first" {
        $Outer = New-TestJunction -Link (Join-Path -Path $script:Root.FullName -ChildPath "outer") -Target $script:Target.FullName
        $Under = New-TestJunction -Link (Join-Path -Path $script:Target.FullName -ChildPath "inside\under") -Target $script:Root.FullName
        $Start = Join-Path -Path $Outer -ChildPath "inside"
        @(Get-OZOReparsePoint -LiteralPath $Start -Ancestors -Recurse) | Should -Be @($Outer, (Join-Path -Path $Start -ChildPath "under"))
        @(Get-OZOReparsePoint -LiteralPath $Start -Ancestors -Recurse | Select-Object -First 1) | Should -Be @($Outer)
        $Under | Should -Not -BeNullOrEmpty
    }
    It "takes brackets literally, and accepts a drive path, a relative path and piped input" {
        $Link = New-TestJunction -Link (Join-Path -Path $script:Root.FullName -ChildPath "l[1]") -Target $script:Target.FullName
        $null = New-Item -ItemType Directory -Path (Join-Path -Path $script:Root.FullName -ChildPath "l1")
        @(Get-OZOReparsePoint -LiteralPath $Link) | Should -Be @($Link)
        @(Get-OZOReparsePoint -LiteralPath (Join-Path -Path $script:Root.FullName -ChildPath "l1")).Count | Should -Be 0
        @(Get-OZOReparsePoint -LiteralPath ("TestDrive:\" + $script:Root.Name + "\l[1]")) | Should -Be @($Link)
        Push-Location -LiteralPath $script:Root.FullName
        Try {
            @(Get-OZOReparsePoint -LiteralPath "l[1]") | Should -Be @($Link)
        } Finally {
            Pop-Location
        }
        @(Get-ChildItem -LiteralPath $script:Root.FullName -Force | Sort-Object -Property Name | Get-OZOReparsePoint) | Should -Be @($Link)
    }
    It "raises a FileNotFoundException for a missing item, and a DirectoryNotFoundException for a missing parent, that a typed Catch can handle" {
        $Missing = Join-Path -Path $script:Root.FullName -ChildPath "missing"
        { Get-OZOReparsePoint -LiteralPath $Missing } | Should -Throw -ExceptionType ([System.IO.FileNotFoundException])
        { Get-OZOReparsePoint -LiteralPath (Join-Path -Path $Missing -ChildPath "child") } | Should -Throw -ExceptionType ([System.IO.DirectoryNotFoundException])
        # As Lab-Create-VMs will: treat a missing path as no problem, but nothing else
        $Result = Try { @(Get-OZOReparsePoint -LiteralPath $Missing).Count } Catch [System.IO.FileNotFoundException], [System.IO.DirectoryNotFoundException] { "missing" }
        $Result | Should -Be "missing"
    }
    It "fails closed with Recurse when a folder under it can't be listed" {
        $Locked = New-Item -ItemType Directory -Path (Join-Path -Path $script:Target.FullName -ChildPath "inside\locked")
        $Acl = Get-Acl -LiteralPath $Locked.FullName
        $Deny = [System.Security.AccessControl.FileSystemAccessRule]::new([System.Security.Principal.WindowsIdentity]::GetCurrent().User, [System.Security.AccessControl.FileSystemRights]::ListDirectory, [System.Security.AccessControl.AccessControlType]::Deny)
        $Acl.AddAccessRule($Deny)
        Set-Acl -LiteralPath $Locked.FullName -AclObject $Acl
        Try {
            { Get-OZOReparsePoint -LiteralPath $script:Target.FullName -Recurse } | Should -Throw -ExceptionType ([System.UnauthorizedAccessException])
        } Finally {
            $Acl = Get-Acl -LiteralPath $Locked.FullName
            $null = $Acl.RemoveAccessRule($Deny)
            Set-Acl -LiteralPath $Locked.FullName -AclObject $Acl
        }
    }
    It "raises an ArgumentException for a path outside the file system" {
        { Get-OZOReparsePoint -LiteralPath "HKCU:\Software" } | Should -Throw -ExceptionType ([System.ArgumentException])
    }
    It "raises an ArgumentException for a provider path that reads as rooted, such as Cert:\ (Contesta T12)" {
        # Cert:\CurrentUser\My resolves to \CurrentUser\My, which .NET calls rooted, so only the provider check refuses it
        Import-Module -Name Microsoft.PowerShell.Security
        $null = Get-PSDrive -Name Cert -ErrorAction Stop
        { Get-OZOReparsePoint -LiteralPath "Cert:\CurrentUser\My" } | Should -Throw -ExceptionType ([System.ArgumentException])
    }
    It "raises an ArgumentException for the device path <Path>, written with <Separator>" -ForEach @(
        @{ Path = "\\?\C:\Windows"; Separator = "backslashes" }
        @{ Path = "//?/C:/Windows"; Separator = "forward slashes" }
        @{ Path = "//./C:/Windows"; Separator = "forward slashes" }
        @{ Path = "\\?\C:/Windows"; Separator = "mixed slashes" }
    ) {
        { Get-OZOReparsePoint -LiteralPath $Path } | Should -Throw -ExceptionType ([System.ArgumentException])
    }
    It "raises a PlatformNotSupportedException off Windows" {
        Mock -ModuleName OZOFiles -CommandName Test-OZOFilesWindows -MockWith { $false }
        { Get-OZOReparsePoint -LiteralPath $script:Target.FullName } | Should -Throw -ExceptionType ([System.PlatformNotSupportedException])
    }
}
