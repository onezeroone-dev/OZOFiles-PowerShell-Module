<#
    .SYNOPSIS
    Replaces the event log and every file-writing command OZOFiles uses with test doubles.
    .DESCRIPTION
    Dot-source this script in a BeforeEach block (Pester mocks must be defined inside a block). It defines these mocks in the OZOFiles module's scope:

    - Write-OZOProvider (OZOLogger) records each call as "Level: Message" in $script:OZOTestLogMessages, so no Windows event is written.
    - Each cmdlet in $OZOTestGuardedCommands (Import-OZOFilesUnderTest.ps1) checks that every target (each element of Path, LiteralPath and Destination) lies inside Pester's TestDrive: drive and throws otherwise, then calls the real cmdlet, passing -WhatIf when the calling OZOFiles function runs under -WhatIf (a mock body doesn't inherit its $WhatIfPreference).
    - Each private wrapper in $OZOTestGuardedWrappers (around a static .NET write, which can't be mocked) checks its path with Assert-OZOTestDriveDotNetPath, because .NET resolves paths against the process's working directory, not the PowerShell location; then it runs the real wrapper's script block, passing -WhatIf the same way when the wrapper supports it, so its result and errors are the real ones. A wrapper the module doesn't have (older code) isn't mocked.

    This is a safety layer: a regression that builds the wrong path fails the test instead of writing elsewhere on the disk. A Module test checks by AST that every command the module calls is either guarded here or on the read-only list.
    .EXAMPLE
    BeforeEach { . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Register-OZOFilesTestDoubles.ps1") }
#>
# Reset the state the test doubles record
$script:OZOTestLogMessages = [System.Collections.Generic.List[String]]::new()

# Replace the event log with a double that records messages
Mock -ModuleName OZOFiles -CommandName Write-OZOProvider -MockWith { $script:OZOTestLogMessages.Add(($PesterBoundParameters.Level + ": " + $PesterBoundParameters.Message)) }
# Guard every file-writing cmdlet, then pass the call to the real one
ForEach ($OZOTestCommand in @($OZOTestGuardedCommands.Keys)) {
    Mock -ModuleName OZOFiles -CommandName $OZOTestCommand -MockWith ([ScriptBlock]::Create('Invoke-OZOGuardedCommand -Command "' + $OZOTestGuardedCommands[$OZOTestCommand] + '" -BoundParameters $PesterBoundParameters'))
}
# Guard every private wrapper around a static .NET write that the module has
$script:OZOTestRealWrappers = @{}
ForEach ($OZOTestWrapper in $OZOTestGuardedWrappers) {
    $OZOTestReal = (& (Get-Module -Name OZOFiles) { Param ($N) Get-Command -Name $N -CommandType Function -ErrorAction SilentlyContinue } $OZOTestWrapper)
    If ($null -ne $OZOTestReal) {
        $script:OZOTestRealWrappers[$OZOTestWrapper] = $OZOTestReal
        Mock -ModuleName OZOFiles -CommandName $OZOTestWrapper -MockWith ([ScriptBlock]::Create('Invoke-OZOGuardedWrapper -Name "' + $OZOTestWrapper + '" -BoundParameters $PesterBoundParameters'))
    }
}