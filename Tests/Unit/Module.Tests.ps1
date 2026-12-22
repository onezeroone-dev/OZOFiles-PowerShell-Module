BeforeAll {
    # Load the module under test and read the manifest
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Import-OZOFilesUnderTest.ps1")
    $script:Manifest = Import-PowerShellDataFile -LiteralPath $OZOTestPsd1Path
    $script:RepoRoot = (Resolve-Path -LiteralPath (Join-Path -Path $PSScriptRoot -ChildPath "..\..")).ProviderPath
    $script:ChangelogPath = Join-Path -Path $script:RepoRoot -ChildPath "CHANGELOG.md"
    $script:Exported = @(
        "Get-OZOAclWriter",
        "Get-OZOChildWriteTime",
        "Get-OZODirectorySummary",
        "Get-OZOFileIsLocked",
        "Get-OZOFileToBase64",
        "Get-OZOReparsePoint",
        "New-OZOAdminOnlyDirectorySecurity",
        "New-OZODirectoryWithSecurity",
        "Set-OZOBase64ToFile",
        "Test-OZOAdminOnlyAcl",
        "Test-OZOPath",
        "Test-OZOZoneIdentifier"
    )
}

Describe "Module files" {
    It "parses the .psm1 without errors" {
        $Tokens = $null
        $ParseErrors = $null
        $null = [System.Management.Automation.Language.Parser]::ParseFile($OZOTestPsm1Path, [ref]$Tokens, [ref]$ParseErrors)
        $ParseErrors | Should -BeNullOrEmpty
    }
    It "has a manifest that Test-ModuleManifest accepts" {
        { Test-ModuleManifest -Path $OZOTestPsd1Path -ErrorAction Stop } | Should -Not -Throw
    }
    It "keeps the .psd1 encoded as UTF-8 with a byte order mark" {
        $Bytes = [System.IO.File]::ReadAllBytes($OZOTestPsd1Path)
        $Bytes[0] | Should -Be 0xEF
        $Bytes[1] | Should -Be 0xBB
        $Bytes[2] | Should -Be 0xBF
        @($Bytes | Where-Object { $_ -eq 0 }).Count | Should -Be 0
    }
    It "keeps the .psd1 and .psm1 content ASCII after any byte order mark" {
        ForEach ($Path in @($OZOTestPsd1Path, $OZOTestPsm1Path)) {
            $Bytes = [System.IO.File]::ReadAllBytes($Path)
            $Start = 0
            If ($Bytes.Count -ge 3 -and $Bytes[0] -eq 0xEF -and $Bytes[1] -eq 0xBB -and $Bytes[2] -eq 0xBF) { $Start = 3 }
            @($Bytes[$Start..($Bytes.Count - 1)] | Where-Object { $_ -gt 127 }).Count | Should -Be 0 -Because $Path
        }
    }
    It "has no trailing whitespace in the .psm1" {
        @(Get-Content -LiteralPath $OZOTestPsm1Path | Where-Object { $_ -match '[ \t]+$' }).Count | Should -Be 0
    }
    It "sets strict mode in the .psm1" {
        (Get-Content -LiteralPath $OZOTestPsm1Path -Raw) | Should -Match '(?m)^Set-StrictMode -Version Latest\r?$'
    }
    It "carries the GPL-2.0-only notice and SPDX identifier at the top of the .psm1" {
        $Head = @(Get-Content -LiteralPath $OZOTestPsm1Path -TotalCount 6)
        $Head[0] | Should -Match '^# Copyright \(C\) 2025-\d{4} Andy Lievertz$'
        ($Head -join "`n") | Should -Match 'version 2 only \(GPL-2\.0-only\)'
        $Head[5] | Should -BeExactly '# SPDX-License-Identifier: GPL-2.0-only'
    }
    It "ships a copy of the repository LICENSE in the module folder" {
        $ModuleLicense = Join-Path -Path (Split-Path -Path $OZOTestPsd1Path -Parent) -ChildPath "LICENSE"
        $RootLicense = Join-Path -Path $script:RepoRoot -ChildPath "LICENSE"
        Test-Path -LiteralPath $ModuleLicense -PathType Leaf | Should -BeTrue
        (Get-FileHash -LiteralPath $ModuleLicense).Hash | Should -Be (Get-FileHash -LiteralPath $RootLicense).Hash
    }
    It "loads the repository copy, not an installed one" {
        (Get-Module -Name OZOFiles).Path | Should -Be $OZOTestPsm1Path
    }
}

Describe "Module manifest" {
    It "uses OZOFiles.psm1 as the root module" {
        $script:Manifest.RootModule | Should -Be "OZOFiles.psm1"
    }
    It "still supports Windows PowerShell 5.1" {
        $script:Manifest.PowerShellVersion | Should -Be "5.1"
    }
    It "declares both Windows PowerShell (Desktop) and PowerShell 7 (Core)" {
        $script:Manifest.CompatiblePSEditions | Should -Contain "Desktop"
        $script:Manifest.CompatiblePSEditions | Should -Contain "Core"
    }
    It "states the copyright holder and GPL-2.0-only" {
        $script:Manifest.Copyright | Should -Match '^Copyright \(C\) 2025-\d{4} Andy Lievertz\.'
        $script:Manifest.Copyright | Should -Match 'GPL-2\.0-only'
    }
    It "doesn't require OZO, whose commands the module doesn't call (Q8, dropped in 1.4.0)" {
        @($script:Manifest.RequiredModules | Where-Object { $_.ModuleName -eq "OZO" }).Count | Should -Be 0
        @($script:Manifest.RequiredModules).Count | Should -Be 1
    }
    It "still requires <Name> <Version> or later" -ForEach @(
        @{ Name = "OZOLogger"; Version = "1.1.0" }
    ) {
        $Required = @($script:Manifest.RequiredModules | Where-Object { $_.ModuleName -eq $Name })
        $Required.Count | Should -Be 1
        $Required[0].ModuleVersion | Should -Be $Version
    }
    It "declares every module whose commands the .psm1 calls" {
        # Find every command the module calls that it doesn't define itself, and the module each one comes from
        $Ast = [System.Management.Automation.Language.Parser]::ParseFile($OZOTestPsm1Path, [ref]$null, [ref]$null)
        $Defined = @($Ast.FindAll({ Param ($Node) $Node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true) | ForEach-Object { $_.Name })
        $Called = @($Ast.FindAll({ Param ($Node) $Node -is [System.Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() } | Where-Object { $null -ne $_ -and $Defined -notcontains $_ } | Sort-Object -Unique)
        $Called.Count | Should -BeGreaterThan 0
        $Required = @($script:Manifest.RequiredModules | ForEach-Object { $_.ModuleName })
        ForEach ($Name in $Called) {
            $Source = (Get-Command -Name $Name -ErrorAction Stop).Source
            If ($Source -notlike "Microsoft.PowerShell.*") {
                $Required | Should -Contain $Source -Because ("the module calls " + $Name)
            }
        }
        $Called | Should -Contain "Write-OZOProvider"
    }
    It "has an explicit FunctionsToExport list with no wildcards" {
        @($script:Manifest.FunctionsToExport).Count | Should -BeGreaterThan 0
        $script:Manifest.FunctionsToExport | Should -Not -Contain "*"
    }
    It "exports no variables by wildcard" {
        @($script:Manifest.VariablesToExport).Count | Should -Be 0
    }
    It "has the same version as the newest CHANGELOG entry" {
        $Versions = @(Get-Content -LiteralPath $script:ChangelogPath | Where-Object { $_ -match '^\|[^|]+\|(\d+\.\d+\.\d+)\|' } | ForEach-Object { [Version]$Matches[1] })
        $Versions.Count | Should -BeGreaterThan 0
        [Version]$script:Manifest.ModuleVersion | Should -Be ($Versions | Sort-Object -Descending | Select-Object -First 1)
    }
    It "points its URIs at this repository" {
        ForEach ($Uri in @($script:Manifest.PrivateData.PSData.LicenseUri, $script:Manifest.PrivateData.PSData.ProjectUri, $script:Manifest.PrivateData.PSData.ReleaseNotes, $script:Manifest.HelpInfoURI)) {
            $Uri | Should -Match '^https://github\.com/onezeroone-dev/OZOFiles-PowerShell-Module(/|$)'
        }
    }
}

Describe "Public API (backwards compatibility guard)" {
    It "exports exactly the twelve documented functions" {
        @((Get-Module -Name OZOFiles).ExportedFunctions.Keys | Sort-Object) | Should -Be ($script:Exported | Sort-Object)
        @($script:Manifest.FunctionsToExport | Sort-Object) | Should -Be ($script:Exported | Sort-Object)
    }
    It "exports no cmdlets, variables or aliases" {
        @((Get-Module -Name OZOFiles).ExportedCmdlets.Keys).Count | Should -Be 0
        @((Get-Module -Name OZOFiles).ExportedVariables.Keys).Count | Should -Be 0
        @((Get-Module -Name OZOFiles).ExportedAliases.Keys).Count | Should -Be 0
    }
    It "keeps <Function> parameter <Name> as <Type>, mandatory: <Mandatory>" -ForEach @(
        @{ Function = "Get-OZOChildWriteTime"; Name = "Oldest"; Type = "System.Management.Automation.SwitchParameter"; Mandatory = $false }
        @{ Function = "Get-OZOChildWriteTime"; Name = "Path"; Type = "System.String"; Mandatory = $false }
        @{ Function = "Get-OZODirectorySummary"; Name = "LongLength"; Type = "System.Int32"; Mandatory = $false }
        @{ Function = "Get-OZODirectorySummary"; Name = "Path"; Type = "System.String"; Mandatory = $true }
        @{ Function = "Get-OZOFileIsLocked"; Name = "Path"; Type = "System.String[]"; Mandatory = $true }
        @{ Function = "Get-OZOFileToBase64"; Name = "Path"; Type = "System.String"; Mandatory = $true }
        @{ Function = "Set-OZOBase64ToFile"; Name = "Base64"; Type = "System.String"; Mandatory = $true }
        @{ Function = "Set-OZOBase64ToFile"; Name = "Path"; Type = "System.String"; Mandatory = $true }
        @{ Function = "Test-OZOPath"; Name = "Path"; Type = "System.String"; Mandatory = $true }
        @{ Function = "Test-OZOPath"; Name = "Writable"; Type = "System.Management.Automation.SwitchParameter"; Mandatory = $false }
        @{ Function = "Get-OZOAclWriter"; Name = "LiteralPath"; Type = "System.String"; Mandatory = $true }
        @{ Function = "Get-OZOAclWriter"; Name = "AclObject"; Type = "System.Security.AccessControl.FileSystemSecurity"; Mandatory = $true }
        @{ Function = "Get-OZOAclWriter"; Name = "IdentityFilter"; Type = "System.String[]"; Mandatory = $false }
        @{ Function = "Get-OZOAclWriter"; Name = "ExcludeInheritOnly"; Type = "System.Management.Automation.SwitchParameter"; Mandatory = $false }
        @{ Function = "Get-OZOAclWriter"; Name = "Right"; Type = "System.Security.AccessControl.FileSystemRights"; Mandatory = $false }
        @{ Function = "Get-OZOReparsePoint"; Name = "LiteralPath"; Type = "System.String"; Mandatory = $true }
        @{ Function = "Get-OZOReparsePoint"; Name = "Ancestors"; Type = "System.Management.Automation.SwitchParameter"; Mandatory = $false }
        @{ Function = "Get-OZOReparsePoint"; Name = "Recurse"; Type = "System.Management.Automation.SwitchParameter"; Mandatory = $false }
        @{ Function = "New-OZODirectoryWithSecurity"; Name = "LiteralPath"; Type = "System.String"; Mandatory = $true }
        @{ Function = "New-OZODirectoryWithSecurity"; Name = "Security"; Type = "System.Security.AccessControl.DirectorySecurity"; Mandatory = $true }
        @{ Function = "New-OZODirectoryWithSecurity"; Name = "CreateParents"; Type = "System.Management.Automation.SwitchParameter"; Mandatory = $false }
        @{ Function = "Test-OZOAdminOnlyAcl"; Name = "RequireAdminOwner"; Type = "System.Management.Automation.SwitchParameter"; Mandatory = $false }
        @{ Function = "Test-OZOAdminOnlyAcl"; Name = "AclObject"; Type = "System.Security.AccessControl.FileSystemSecurity"; Mandatory = $true }
        @{ Function = "Test-OZOZoneIdentifier"; Name = "LiteralPath"; Type = "System.String"; Mandatory = $true }
    ) {
        $Parameter = (Get-Command -Name $Function).Parameters[$Name]
        $Parameter | Should -Not -BeNullOrEmpty
        $Parameter.ParameterType.FullName | Should -Be $Type
        @($Parameter.Attributes | Where-Object { $_ -is [System.Management.Automation.ParameterAttribute] -and $_.Mandatory }).Count -gt 0 | Should -Be $Mandatory
    }
    It "keeps -WhatIf and -Confirm on <Function>, which 1.1.0 declared" -ForEach @(
        @{ Function = "Get-OZOChildWriteTime" }
        @{ Function = "Get-OZOFileToBase64" }
        @{ Function = "Set-OZOBase64ToFile" }
        @{ Function = "Test-OZOPath" }
        @{ Function = "New-OZODirectoryWithSecurity" }
    ) {
        (Get-Command -Name $Function).Parameters.Keys | Should -Contain "WhatIf"
        (Get-Command -Name $Function).Parameters.Keys | Should -Contain "Confirm"
    }
    It "keeps pipeline input on <Function> -<Name>" -ForEach @(
        @{ Function = "Get-OZOFileIsLocked"; Name = "Path" }
        @{ Function = "Get-OZOFileToBase64"; Name = "Path" }
        @{ Function = "Set-OZOBase64ToFile"; Name = "Base64" }
        @{ Function = "Test-OZOPath"; Name = "Path" }
        @{ Function = "Get-OZOAclWriter"; Name = "LiteralPath" }
        @{ Function = "Get-OZOReparsePoint"; Name = "LiteralPath" }
        @{ Function = "Test-OZOAdminOnlyAcl"; Name = "AclObject" }
        @{ Function = "Test-OZOZoneIdentifier"; Name = "LiteralPath" }
    ) {
        @((Get-Command -Name $Function).Parameters[$Name].Attributes | Where-Object { $_ -is [System.Management.Automation.ParameterAttribute] -and $_.ValueFromPipeline }).Count | Should -BeGreaterThan 0
    }
    It "keeps the FullName and PSPath aliases of Get-OZOFileIsLocked -Path" {
        (Get-Command -Name Get-OZOFileIsLocked).Parameters["Path"].Aliases | Should -Contain "FullName"
        (Get-Command -Name Get-OZOFileIsLocked).Parameters["Path"].Aliases | Should -Contain "PSPath"
    }
}

Describe "Help links" {
    It "points the .LINK of <Function> at its Documentation page in this repository" -ForEach @(
        @{ Function = "Get-OZOChildWriteTime" }
        @{ Function = "Get-OZODirectorySummary" }
        @{ Function = "Get-OZOFileIsLocked" }
        @{ Function = "Get-OZOFileToBase64" }
        @{ Function = "Set-OZOBase64ToFile" }
        @{ Function = "Test-OZOPath" }
        @{ Function = "Get-OZOAclWriter" }
        @{ Function = "Get-OZOReparsePoint" }
        @{ Function = "New-OZOAdminOnlyDirectorySecurity" }
        @{ Function = "New-OZODirectoryWithSecurity" }
        @{ Function = "Test-OZOAdminOnlyAcl" }
        @{ Function = "Test-OZOZoneIdentifier" }
    ) {
        $Uris =@((Get-Help -Name $Function -Full).relatedLinks.navigationLink | Where-Object { $null -ne $_ } | ForEach-Object { $_.uri } | Where-Object { [String]::IsNullOrEmpty($_) -eq $false })
        $Uris.Count | Should -Be 1
        $Uris[0] | Should -BeExactly ("https://github.com/onezeroone-dev/OZOFiles-PowerShell-Module/blob/main/Documentation/" + $Function + ".md")
        Test-Path -LiteralPath (Join-Path -Path $script:RepoRoot -ChildPath ("Documentation\" + $Function + ".md")) -PathType Leaf | Should -BeTrue
    }
}

Describe "Test safety layer" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
    }
    It "accepts targets inside TestDrive in every form, and refuses any outside it, in any element, or no target at all" {
        $Inside = (New-OZOTestFolder)
        { Assert-OZOTestDriveTarget -BoundParameters @{ Path = @($Inside.FullName) } } | Should -Not -Throw
        { Assert-OZOTestDriveTarget -BoundParameters @{ LiteralPath = ("TestDrive:\" + $Inside.Name + "\x") } } | Should -Not -Throw
        { Assert-OZOTestDriveTarget -BoundParameters @{ Path = ("Microsoft.PowerShell.Core\FileSystem::" + $Inside.FullName + "\x") } } | Should -Not -Throw
        { Assert-OZOTestDriveTarget -BoundParameters @{ Path = @($Inside.FullName, $env:TEMP) } } | Should -Throw "*refused*"
        { Assert-OZOTestDriveTarget -BoundParameters @{ Path = ($Inside.FullName + "\..\..\escape") } } | Should -Throw "*refused*"
        { Assert-OZOTestDriveTarget -BoundParameters @{ LiteralPath = @($Inside.FullName); Destination = $env:TEMP } } | Should -Throw "*refused*"
        { Assert-OZOTestDriveTarget -BoundParameters @{ Path = "" } } | Should -Throw "*refused*"
        { Assert-OZOTestDriveTarget -BoundParameters @{ Name = "A" } } | Should -Throw "*no target*"
    }
    It "refuses a relative target when the current location is outside TestDrive" {
        Push-Location -LiteralPath $env:TEMP
        Try {
            { Assert-OZOTestDriveTarget -BoundParameters @{ Path = "relative.txt" } } | Should -Throw "*refused*"
        } Finally {
            Pop-Location
        }
    }
    It "accepts only fully qualified TestDrive paths for .NET writes, whatever the process directory and PowerShell location" {
        # Contesta's mutant M37 wrote a real file to the process directory: .NET resolves relative paths against it, not Get-Location
        $Inside = New-OZOTestFolder
        $ProcessDir = New-OZOTestFolder
        $SavedProcessDir = [System.Environment]::CurrentDirectory
        Push-Location -LiteralPath $Inside.FullName
        Try {
            [System.Environment]::CurrentDirectory = $ProcessDir.FullName
            { Assert-OZOTestDriveDotNetPath -Path (Join-Path -Path $Inside.FullName -ChildPath "x.bin") } | Should -Not -Throw
            { Assert-OZOTestDriveDotNetPath -Path (Join-Path -Path $Inside.FullName -ChildPath "x.txt:stream") } | Should -Not -Throw
            ForEach ($Refused in @("x.bin", ".\x.bin", "\x.bin", ($Inside.FullName.Substring(0, 2) + "x.bin"), ("TestDrive:\" + $Inside.Name + "\x.bin"), ("Microsoft.PowerShell.Core\FileSystem::" + $Inside.FullName + "\x.bin"), ("\\?\" + $Inside.FullName + "\x.bin"), ("\\.\" + $Inside.FullName + "\x.bin"), ($Inside.FullName + "\..\..\..\escape.bin"), "", $null)) {
                { Assert-OZOTestDriveDotNetPath -Path $Refused } | Should -Throw "*Test safety*" -Because ("'" + $Refused + "' must be refused")
            }
            # A relative path given to the guarded wrapper is refused, and nothing reaches the process directory
            { & (Get-Module -Name OZOFiles) { Write-OZOFilesByteArray -Path "m37.bin" -Bytes ([Byte[]]@(1)) } } | Should -Throw "*Test safety*"
            { & (Get-Module -Name OZOFiles) { New-OZOFilesProbeFile -LiteralPath "m37probe.tmp" } } | Should -Throw "*Test safety*"
            @(Get-ChildItem -LiteralPath $ProcessDir.FullName -Force).Count | Should -Be 0
            @(Get-ChildItem -LiteralPath $Inside.FullName -Force).Count | Should -Be 0
        } Finally {
            [System.Environment]::CurrentDirectory = $SavedProcessDir
            Pop-Location
        }
    }
    It "guards <Command> in the module's scope" -ForEach @(
        @{ Command = "New-Item"; Extra = @{ ItemType = "File" } }
        @{ Command = "Remove-Item"; Extra = @{} }
        @{ Command = "Set-Content"; Extra = @{ Value = "x" } }
        @{ Command = "Add-Content"; Extra = @{ Value = "x" } }
        @{ Command = "Clear-Content"; Extra = @{} }
        @{ Command = "Set-Item"; Extra = @{ Value = "x" } }
        @{ Command = "Clear-Item"; Extra = @{} }
        @{ Command = "Copy-Item"; Extra = @{ Destination = "X" } }
        @{ Command = "Move-Item"; Extra = @{ Destination = "X" } }
        @{ Command = "Rename-Item"; Extra = @{ NewName = "X" } }
    ) {
        # Every mandatory parameter is supplied, so nothing can prompt; the path's parent doesn't exist, so even a broken guard writes nothing
        $Splat = @{ Path = (Join-Path -Path $env:TEMP -ChildPath ("OZOFilesTestSafetyNeverCreated" + [Guid]::NewGuid().ToString("N") + "\missing\x.txt")); ErrorAction = "Stop" } + $Extra
        { & (Get-Module -Name OZOFiles) { Param ($C, $S) & $C @S } $Command $Splat } | Should -Throw "*Test safety*"
        Test-Path -LiteralPath $Splat.Path | Should -BeFalse
    }
    It "guards Set-Acl in the module's scope" {
        $Outside = Join-Path -Path $env:TEMP -ChildPath ("OZOFilesTestSafetyNeverCreated" + [Guid]::NewGuid().ToString("N") + "\missing\x.txt")
        { & (Get-Module -Name OZOFiles) { Param ($P) Set-Acl -Path $P -AclObject (Get-Acl -LiteralPath $env:TEMP) -ErrorAction Stop } $Outside } | Should -Throw "*Test safety*"
        Test-Path -LiteralPath $Outside | Should -BeFalse
    }
    It "guards every private .NET-write wrapper the module defines, and the module defines all of them" {
        $Defined = @(& (Get-Module -Name OZOFiles) { Get-Command -Module OZOFiles -CommandType Function } | ForEach-Object { $_.Name })
        ForEach ($Wrapper in $OZOTestGuardedWrappers) {
            $Defined | Should -Contain $Wrapper
            $script:OZOTestRealWrappers.ContainsKey($Wrapper) | Should -BeTrue
        }
        $Outside = Join-Path -Path $env:TEMP -ChildPath ("OZOFilesTestSafetyNeverCreated" + [Guid]::NewGuid().ToString("N") + "\missing\x.bin")
        { & (Get-Module -Name OZOFiles) { Param ($P) Write-OZOFilesByteArray -Path $P -Bytes ([Byte[]]@(1)) } $Outside } | Should -Throw "*Test safety*"
        { & (Get-Module -Name OZOFiles) { Param ($P) New-OZOFilesProbeFile -LiteralPath $P } $Outside } | Should -Throw "*Test safety*"
        { & (Get-Module -Name OZOFiles) { Param ($P) New-OZOFilesDirectoryWithAcl -LiteralPath $P -Security ([System.Security.AccessControl.DirectorySecurity]::new()) } $Outside } | Should -Throw "*Test safety*"
        Test-Path -LiteralPath $Outside | Should -BeFalse
    }
    It "calls no command that is neither guarded, nor known to be read-only, nor defined in the module" {
        $Ast = [System.Management.Automation.Language.Parser]::ParseFile($OZOTestPsm1Path, [ref]$null, [ref]$null)
        $Defined = @($Ast.FindAll({ Param ($Node) $Node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true) | ForEach-Object { $_.Name })
        $Called = @($Ast.FindAll({ Param ($Node) $Node -is [System.Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() } | Sort-Object -Unique)
        $Called.Count | Should -BeGreaterThan 0
        # A command called through a variable or expression has no static name, and can't be classified
        $Called | Should -Not -Contain $null
        ForEach ($Name in $Called) {
            $Known = ($OZOTestGuardedCommands.Contains($Name) -or $OZOTestReadOnlyCommands -contains $Name -or $Defined -contains $Name)
            $Known | Should -BeTrue -Because ("the module calls " + $Name + "; guard it in Register-OZOFilesTestDoubles.ps1 or, if it can't write, add it to the read-only list")
        }
        # Every guarded wrapper the module defines is called only through its name
        ForEach ($Wrapper in $OZOTestGuardedWrappers) { $Defined | Should -Contain $Wrapper }
    }
    It "has exactly the known static .NET file-system calls that can write or open files, each in its expected function" {
        # Writes must go through the guarded wrappers; the Open calls are visible here so that a new one gets reviewed
        $Ast = [System.Management.Automation.Language.Parser]::ParseFile($OZOTestPsm1Path, [ref]$null, [ref]$null)
        $Calls = @($Ast.FindAll({ Param ($Node) $Node -is [System.Management.Automation.Language.InvokeMemberExpressionAst] -and $Node.Static -and $Node.Expression -is [System.Management.Automation.Language.TypeExpressionAst] -and $Node.Expression.TypeName.FullName -match '^(System\.)?IO\.(File|Directory|FileInfo|DirectoryInfo|FileStream|StreamWriter|BinaryWriter|FileSystemAclExtensions)$' -and $Node.Member.Value -match '^(Write|Create|Delete|Move|Copy|Replace|Append|Set|Open|Encrypt|Decrypt|new$)' }, $true) | ForEach-Object {
            $Owner = $_.Parent
            While ($null -ne $Owner -and $Owner -isnot [System.Management.Automation.Language.FunctionDefinitionAst]) { $Owner = $Owner.Parent }
            ($_.Expression.TypeName.FullName -replace '^System\.', '') + "::" + $_.Member.Value + " in " + $(If ($null -eq $Owner) { "(class)" } Else { $Owner.Name })
        } | Sort-Object)
        $Calls | Should -Be (@(
            "IO.Directory::CreateDirectory in New-OZOFilesDirectoryWithAcl",
            "IO.DirectoryInfo::new in New-OZOFilesDirectoryWithAcl",
            "IO.File::Open in Get-OZOFileIsLocked",
            "IO.File::Open in Test-OZOFilesFileOpen",
            "IO.File::WriteAllBytes in Write-OZOFilesByteArray",
            "IO.FileStream::new in New-OZOFilesProbeFile",
            "IO.FileSystemAclExtensions::Create in New-OZOFilesDirectoryWithAcl"
        ) | Sort-Object)
        # No stream or writer objects are made with New-Object either
        @($Ast.FindAll({ Param ($Node) $Node -is [System.Management.Automation.Language.CommandAst] -and $Node.GetCommandName() -eq "New-Object" }, $true)).Count | Should -Be 0
    }
    It "reaches the class methods with the Write-OZOProvider double" {
        $null = Get-OZODirectorySummary -Path (Join-Path -Path (New-OZOTestFolder).FullName -ChildPath "missing")
        Should -Invoke -ModuleName OZOFiles -CommandName Write-OZOProvider -Times 1 -Exactly
        $script:OZOTestLogMessages.Count | Should -Be 1
    }
}