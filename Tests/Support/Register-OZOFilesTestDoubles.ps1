<#
    .SYNOPSIS
    Replaces the event log and every file-writing command OZOFiles uses with test doubles.
    .DESCRIPTION
    Dot-source this script in a BeforeEach block (Pester mocks must be defined inside a block). It defines these mocks in the OZOFiles module's scope:

    - Write-OZOProvider (OZOLogger) records each call as "Level: Message" in $script:OZOTestLogMessages, so no Windows event is written.
    - New-Item, Remove-Item, Set-Content, Add-Content, Clear-Content, Out-File, Copy-Item, Move-Item, Rename-Item and Set-Acl check that every target (each element of Path, LiteralPath and Destination) lies inside Pester's TestDrive: drive and throw otherwise, then call the real cmdlet, passing -WhatIf when the calling OZOFiles function runs under -WhatIf (a mock body doesn't inherit its $WhatIfPreference).
    - Write-OZOFilesByteArray, the module's private wrapper around [System.IO.File]::WriteAllBytes (a static .NET call that can't be mocked), checks its Path the same way, then runs the real wrapper. The wrapper exists from version 1.2.0; on older code it isn't mocked.

    This is a safety layer: a regression that builds the wrong path fails the test instead of writing elsewhere on the disk. It needs Assert-OZOTestDriveTarget, which Import-OZOFilesUnderTest.ps1 defines.
    .EXAMPLE
    BeforeEach { . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1") }
#>
# Reset the state the test doubles record
$script:OZOTestLogMessages = [System.Collections.Generic.List[String]]::new()

# Replace the event log with a double that records messages
Mock -ModuleName OZOFiles -CommandName Write-OZOProvider -MockWith { $script:OZOTestLogMessages.Add(($PesterBoundParameters.Level + ": " + $PesterBoundParameters.Message)) }
# Guard every file-writing cmdlet, then pass the call to the real one
Mock -ModuleName OZOFiles -CommandName New-Item -MockWith { Invoke-OZOGuardedCommand -Command "Microsoft.PowerShell.Management\New-Item" -BoundParameters $PesterBoundParameters }
Mock -ModuleName OZOFiles -CommandName Remove-Item -MockWith { Invoke-OZOGuardedCommand -Command "Microsoft.PowerShell.Management\Remove-Item" -BoundParameters $PesterBoundParameters }
Mock -ModuleName OZOFiles -CommandName Set-Content -MockWith { Invoke-OZOGuardedCommand -Command "Microsoft.PowerShell.Management\Set-Content" -BoundParameters $PesterBoundParameters }
Mock -ModuleName OZOFiles -CommandName Add-Content -MockWith { Invoke-OZOGuardedCommand -Command "Microsoft.PowerShell.Management\Add-Content" -BoundParameters $PesterBoundParameters }
Mock -ModuleName OZOFiles -CommandName Clear-Content -MockWith { Invoke-OZOGuardedCommand -Command "Microsoft.PowerShell.Management\Clear-Content" -BoundParameters $PesterBoundParameters }
Mock -ModuleName OZOFiles -CommandName Out-File -MockWith { Invoke-OZOGuardedCommand -Command "Microsoft.PowerShell.Utility\Out-File" -BoundParameters $PesterBoundParameters -Targets @{ Path = @(@($PesterBoundParameters.FilePath) + @($PesterBoundParameters.LiteralPath) | Where-Object { $null -ne $_ }) } }
Mock -ModuleName OZOFiles -CommandName Copy-Item -MockWith { Invoke-OZOGuardedCommand -Command "Microsoft.PowerShell.Management\Copy-Item" -BoundParameters $PesterBoundParameters }
Mock -ModuleName OZOFiles -CommandName Move-Item -MockWith { Invoke-OZOGuardedCommand -Command "Microsoft.PowerShell.Management\Move-Item" -BoundParameters $PesterBoundParameters }
Mock -ModuleName OZOFiles -CommandName Rename-Item -MockWith { Invoke-OZOGuardedCommand -Command "Microsoft.PowerShell.Management\Rename-Item" -BoundParameters $PesterBoundParameters }
Mock -ModuleName OZOFiles -CommandName Set-Acl -MockWith { Invoke-OZOGuardedCommand -Command "Microsoft.PowerShell.Security\Set-Acl" -BoundParameters $PesterBoundParameters }
# Determine if the module has the private WriteAllBytes wrapper (1.2.0 and later)
$script:OZOTestRealByteWriter = (& (Get-Module -Name OZOFiles) { Get-Command -Name Write-OZOFilesByteArray -CommandType Function -ErrorAction SilentlyContinue })
If ($null -ne $script:OZOTestRealByteWriter) {
    # Guard the wrapper, then run the real wrapper's script block, so its result and its errors are the real ones
    Mock -ModuleName OZOFiles -CommandName Write-OZOFilesByteArray -MockWith {
        Assert-OZOTestDriveTarget -BoundParameters @{ Path = $PesterBoundParameters.Path }
        & $script:OZOTestRealByteWriter.ScriptBlock @PesterBoundParameters
    }
}
