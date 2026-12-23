BeforeAll {
    # Load the module under test
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Import-OZOFilesUnderTest.ps1")
    # The stream Windows adds to a downloaded file
    $script:ZoneText = "[ZoneTransfer]`r`nZoneId=3"
}

Describe "Test-OZOZoneIdentifier" {
    BeforeEach {
        . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1")
        $script:Folder = New-OZOTestFolder
        $script:Marked = Join-Path -Path $script:Folder.FullName -ChildPath "marked.iso"
        $script:Plain = Join-Path -Path $script:Folder.FullName -ChildPath "plain.iso"
        Set-Content -LiteralPath $script:Marked -Value "iso"
        Set-Content -LiteralPath $script:Marked -Stream "Zone.Identifier" -Value $script:ZoneText
        Set-Content -LiteralPath $script:Plain -Value "iso"
    }
    It "returns True for a file with a Zone.Identifier stream" {
        Test-OZOZoneIdentifier -LiteralPath $script:Marked | Should -BeTrue
    }
    It "returns False for a file without one" {
        Test-OZOZoneIdentifier -LiteralPath $script:Plain | Should -BeFalse
    }
    It "returns False for a file with only another stream" {
        Set-Content -LiteralPath $script:Plain -Stream "Other" -Value "x"
        Test-OZOZoneIdentifier -LiteralPath $script:Plain | Should -BeFalse
    }
    It "returns False, without an error, for a path that doesn't exist" {
        # -ErrorVariable also records errors caught inside the function, so read the error stream itself
        $Output = @(Test-OZOZoneIdentifier -LiteralPath (Join-Path -Path $script:Folder.FullName -ChildPath "missing.iso") 2>&1)
        $Output.Count | Should -Be 1
        $Output[0] | Should -BeFalse
    }
    It "returns False, without an error, for a missing path with brackets: '<Name>' (Contesta 1.4.0; Windows PowerShell 5.1 returned True)" -ForEach @(
        @{ Name = "x [1].iso" }
        @{ Name = "missing [1]\x.iso" }
    ) {
        # In Windows PowerShell 5.1, Get-Item -LiteralPath -Stream returns nothing, with no error, for these paths
        $Output = @(Test-OZOZoneIdentifier -LiteralPath (Join-Path -Path $script:Folder.FullName -ChildPath $Name) 2>&1)
        $Output.Count | Should -Be 1
        $Output[0] | Should -BeFalse
    }
    It "takes brackets literally: '<Marked>' is marked and '<Unmarked>' isn't" -ForEach @(
        @{ Marked = "a[1].iso"; Unmarked = "a1.iso" }
        @{ Marked = "b1.iso"; Unmarked = "b[1].iso" }
    ) {
        Set-Content -LiteralPath (Join-Path -Path $script:Folder.FullName -ChildPath $Marked) -Value "iso"
        Set-Content -LiteralPath (Join-Path -Path $script:Folder.FullName -ChildPath $Marked) -Stream "Zone.Identifier" -Value $script:ZoneText
        Set-Content -LiteralPath (Join-Path -Path $script:Folder.FullName -ChildPath $Unmarked) -Value "iso"
        Test-OZOZoneIdentifier -LiteralPath (Join-Path -Path $script:Folder.FullName -ChildPath $Marked) | Should -BeTrue
        Test-OZOZoneIdentifier -LiteralPath (Join-Path -Path $script:Folder.FullName -ChildPath $Unmarked) | Should -BeFalse
    }
    It "accepts a PowerShell drive path" {
        Test-OZOZoneIdentifier -LiteralPath ("TestDrive:\" + $script:Folder.Name + "\marked.iso") | Should -BeTrue
    }
    It "returns one result for each piped path or Get-ChildItem item, in order" {
        @($script:Plain, $script:Marked | Test-OZOZoneIdentifier) | Should -Be @($false, $true)
        @(Get-ChildItem -LiteralPath $script:Folder.FullName -File | Sort-Object -Property Name | Test-OZOZoneIdentifier) | Should -Be @($true, $false)
    }
    It "changes neither the file nor its mark" {
        $Before = (Get-Item -LiteralPath $script:Marked).LastWriteTimeUtc
        $null = Test-OZOZoneIdentifier -LiteralPath $script:Marked
        (Get-Item -LiteralPath $script:Marked).LastWriteTimeUtc | Should -Be $Before
        (Get-Content -LiteralPath $script:Marked -Stream "Zone.Identifier" -Raw).Trim() | Should -Be $script:ZoneText
    }
    It "raises a PlatformNotSupportedException off Windows, before reading anything" {
        Mock -ModuleName OZOFiles -CommandName Test-OZOFilesWindows -MockWith { $false }
        Mock -ModuleName OZOFiles -CommandName Get-Item -MockWith { throw "Get-Item must not run" }
        { Test-OZOZoneIdentifier -LiteralPath $script:Marked } | Should -Throw -ExceptionType ([System.PlatformNotSupportedException])
        Should -Invoke -ModuleName OZOFiles -CommandName Get-Item -Times 0 -Exactly
    }
}
