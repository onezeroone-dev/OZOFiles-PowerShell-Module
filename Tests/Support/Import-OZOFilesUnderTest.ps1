<#
    .SYNOPSIS
    Loads the OZOFiles module from this repository for the unit tests, and defines the test helpers.
    .DESCRIPTION
    Imports OZOFiles\OZOFiles.psd1 from the repository, only once per session (Windows PowerShell 5.1 binds class methods to the first import, so a second import would hide the mocks from them). If an OZOFiles module from another path (for example the copy installed from the PowerShell Gallery) is already loaded, the script throws, so the tests can never run against the wrong copy. The manifest's RequiredModules load from the installed copies; the tests replace Write-OZOProvider (OZOLogger) with a test double (see Register-OZOFilesTestDoubles.ps1).

    It also sets $OZOTestPsd1Path and $OZOTestPsm1Path, the full paths of the manifest and module file, and defines:
    - New-OZOTestFolder, which creates a new, uniquely named folder under Pester's TestDrive: drive and returns it as a DirectoryInfo.
    - Invoke-OZOInModule, which runs a script block inside the module, where its classes and private functions are visible.
    - Assert-OZOTestDriveTarget, which the write guards in Register-OZOFilesTestDoubles.ps1 use.
    .EXAMPLE
    . (Join-Path -Path $PSScriptRoot -ChildPath "..\Support\Import-OZOFilesUnderTest.ps1")
    Dot-source this script in a BeforeAll block to load the module under test.
#>
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '', Justification = 'The test files dot-source this script; they and Register-OZOFilesTestDoubles.ps1 read the shared lists it sets.')]
Param ()
# Get the full paths of the module manifest and module file
$OZOTestPsd1Path = (Resolve-Path -LiteralPath (Join-Path -Path $PSScriptRoot -ChildPath "..\..\OZOFiles\OZOFiles.psd1")).ProviderPath
$OZOTestPsm1Path = (Resolve-Path -LiteralPath (Join-Path -Path $PSScriptRoot -ChildPath "..\..\OZOFiles\OZOFiles.psm1")).ProviderPath
# Get any OZOFiles module that is already loaded
$OZOTestLoaded = @(Get-Module -Name OZOFiles)
# Determine if no OZOFiles module is loaded
If ($OZOTestLoaded.Count -eq 0) {
    # Not loaded; import the repository copy into the global scope
    Import-Module -Name $OZOTestPsd1Path -Global -ErrorAction Stop
} ElseIf (@($OZOTestLoaded | Where-Object { $_.Path -ne $OZOTestPsm1Path }).Count -gt 0) {
    # Another copy is loaded; refuse to test it
    throw ("An OZOFiles module from another path is loaded (" + (($OZOTestLoaded | ForEach-Object { $_.Path }) -join ", ") + "). Run the tests in a new session with -NoProfile.")
}

Function New-OZOTestFolder {
    <#
        .SYNOPSIS
        Creates a new, uniquely named folder under TestDrive: and returns it.
        .DESCRIPTION
        TestDrive: persists across the It blocks of a Describe, so every test that needs a folder creates its own. Returns the DirectoryInfo, whose FullName is the real file-system path.
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Test helper that creates folders only under the TestDrive: drive, which Pester removes after the run.')]
    [CmdletBinding()]
    [OutputType([System.IO.DirectoryInfo])]
    Param ()
    # Create and return a folder with a unique name
    return (New-Item -ItemType Directory -Path ("TestDrive:\F" + [Guid]::NewGuid().ToString("N")) -ErrorAction Stop)
}

Function Invoke-OZOInModule {
    <#
        .SYNOPSIS
        Runs a script block inside the OZOFiles module, where its classes and private functions are visible.
        .PARAMETER ScriptBlock
        The code to run. It receives ArgumentList as its arguments.
        .PARAMETER ArgumentList
        The arguments to pass to the script block.
    #>
    [CmdletBinding()]
    Param (
        [Parameter(Mandatory = $true)][ScriptBlock]$ScriptBlock,
        [Parameter(Mandatory = $false)][Object[]]$ArgumentList = @()
    )
    # Run the script block in the module's scope
    & (Get-Module -Name OZOFiles) ([ScriptBlock]::Create($ScriptBlock.ToString())) @ArgumentList
}

# The file-writing cmdlets that Register-OZOFilesTestDoubles.ps1 guards, with the module-qualified name of each real cmdlet
$OZOTestGuardedCommands = [Ordered]@{
    "New-Item"      = "Microsoft.PowerShell.Management\New-Item"
    "Remove-Item"   = "Microsoft.PowerShell.Management\Remove-Item"
    "Set-Content"   = "Microsoft.PowerShell.Management\Set-Content"
    "Add-Content"   = "Microsoft.PowerShell.Management\Add-Content"
    "Clear-Content" = "Microsoft.PowerShell.Management\Clear-Content"
    "Set-Item"      = "Microsoft.PowerShell.Management\Set-Item"
    "Clear-Item"    = "Microsoft.PowerShell.Management\Clear-Item"
    "Copy-Item"     = "Microsoft.PowerShell.Management\Copy-Item"
    "Move-Item"     = "Microsoft.PowerShell.Management\Move-Item"
    "Rename-Item"   = "Microsoft.PowerShell.Management\Rename-Item"
    "Set-Acl"       = "Microsoft.PowerShell.Security\Set-Acl"
}
# The private wrappers around static .NET writes, which Register-OZOFilesTestDoubles.ps1 guards with Assert-OZOTestDriveDotNetPath
$OZOTestGuardedWrappers = @("Write-OZOFilesByteArray", "New-OZOFilesProbeFile", "New-OZOFilesDirectoryWithAcl")
# The commands the module may call without a guard, because they don't write to the file system (Out-File, Tee-Object, Export-*, Expand-Archive and the like must never be added here)
$OZOTestReadOnlyCommands = @("Add-Member", "Export-ModuleMember", "ForEach-Object", "Get-Acl", "Get-ChildItem", "Get-Date", "Get-Item", "Get-Location", "Join-Path", "New-Guid", "Out-Null", "Set-StrictMode", "Test-Path", "Where-Object", "Write-OZOProvider", "Write-Verbose", "Write-Warning")

Function Assert-OZOTestDriveDotNetPath {
    <#
        .SYNOPSIS
        Throws unless a path that a static .NET call will use lies inside the TestDrive: drive.
        .DESCRIPTION
        .NET resolves a relative path against [Environment]::CurrentDirectory (normally the folder the test run started in), not the PowerShell location, and knows nothing of PowerShell drives. So the path must be fully qualified ("C:\..."): a relative, drive-relative ("C:x", "\x"), PSDrive-qualified ("TestDrive:\x"), provider-qualified or device ("\\?\", "\\.\") path is refused. A trailing alternate data stream (":name") is ignored for the check. The path is normalised with [System.IO.Path]::GetFullPath, so ".." can't escape.
        .PARAMETER Path
        The path to check.
    #>
    [CmdletBinding()]
    Param (
        [Parameter(Mandatory = $false)][AllowEmptyString()][AllowNull()][String]$Path
    )
    # Determine if the path is fully qualified with a drive letter
    If ([String]::IsNullOrEmpty($Path) -eq $true -or $Path -notmatch '^[A-Za-z]:\\') {
        throw ("Test safety: refused a .NET file write to a path that isn't fully qualified: '" + $Path + "'")
    }
    # Leave out an alternate data stream name, then normalise
    $Base = $Path
    If ($Path.IndexOf(":", 2) -ge 0) { $Base = $Path.Substring(0, $Path.IndexOf(":", 2)) }
    $Resolved = $null
    Try { $Resolved = [System.IO.Path]::GetFullPath($Base) } Catch { $Resolved = $null }
    $Root = ((Get-PSDrive -Name TestDrive -ErrorAction Stop).Root.TrimEnd("\") + "\")
    If ($null -eq $Resolved -or $Resolved.StartsWith($Root, [StringComparison]::OrdinalIgnoreCase) -eq $false) {
        throw ("Test safety: refused a .NET file write outside TestDrive: '" + $Path + "'")
    }
}

Function Invoke-OZOOutsideTry {
    <#
        .SYNOPSIS
        Runs a script block in a nested pipeline of the current runspace, outside the test's enclosing try, and returns its output and errors.
        .DESCRIPTION
        Pester runs every test inside a try block, and a statement-terminating error (such as a .NET method's exception) always reaches an enclosing try. A caller without one sees different behaviour: the error is written and the function carries on. A nested pipeline in the current runspace doesn't see the test's try, but shares its session state, so the module under test and its mocks and guards stay in force. Returns an object with Output (the results) and Errors (the error records). Verified on 5.1 and 7.
        .PARAMETER ScriptBlock
        The code to run. It receives ArgumentList as its arguments; it can't see the test's variables.
        .PARAMETER ArgumentList
        The arguments to pass to the script block.
    #>
    [CmdletBinding()]
    Param (
        [Parameter(Mandatory = $true)][ScriptBlock]$ScriptBlock,
        [Parameter(Mandatory = $false)][Object[]]$ArgumentList = @()
    )
    $Nested = [PowerShell]::Create([System.Management.Automation.RunspaceMode]::CurrentRunspace)
    Try {
        $null = $Nested.AddScript($ScriptBlock.ToString())
        ForEach ($Argument in $ArgumentList) { $null = $Nested.AddArgument($Argument) }
        $Output = @($Nested.Invoke())
        return [PSCustomObject]@{ Output = $Output; Errors = @($Nested.Streams.Error) }
    } Finally {
        $Nested.Dispose()
    }
}

Function Get-OZOCallerWhatIf {
    <#
        .SYNOPSIS
        Returns the $WhatIfPreference in effect in the OZOFiles function that called a mocked cmdlet.
        .DESCRIPTION
        A mock's body runs in the test file's session state, so it doesn't inherit the $WhatIfPreference that -WhatIf sets inside the module function calling it. Without this, a guarded New-Item would create a file that the real cmdlet would only have described. The function walks the call stack from the nearest OZOFiles frame outwards, and returns the first WhatIfPreference defined in an OZOFiles frame, or the global preference if none is.
    #>
    [CmdletBinding()]
    [OutputType([Boolean])]
    Param ()
    ForEach ($Frame in @(Get-PSCallStack)) {
        $Module = $null
        If ($null -ne $Frame.InvocationInfo -and $null -ne $Frame.InvocationInfo.MyCommand) { $Module = $Frame.InvocationInfo.MyCommand.Module }
        If ($null -ne $Module -and $Module.Name -eq "OZOFiles") {
            $Variables = $Frame.GetFrameVariables()
            If ($Variables.ContainsKey("WhatIfPreference") -eq $true) { return [Boolean]$Variables["WhatIfPreference"].Value }
        }
    }
    return [Boolean]$global:WhatIfPreference
}

Function Invoke-OZOGuardedCommand {
    <#
        .SYNOPSIS
        Checks a mocked file-writing cmdlet's targets, then calls the real cmdlet with the caller's -WhatIf.
        .PARAMETER Command
        The module-qualified name of the real cmdlet.
        .PARAMETER BoundParameters
        The mock's $PesterBoundParameters.
        .PARAMETER Targets
        The bound parameters to check, when they differ from BoundParameters (for example Out-File's FilePath).
    #>
    [CmdletBinding()]
    Param (
        [Parameter(Mandatory = $true)][String]$Command,
        [Parameter(Mandatory = $true)][System.Collections.IDictionary]$BoundParameters,
        [Parameter(Mandatory = $false)][System.Collections.IDictionary]$Targets = $null
    )
    If ($null -eq $Targets) { $Targets = $BoundParameters }
    Assert-OZOTestDriveTarget -BoundParameters $Targets
    $Splat = @{}
    ForEach ($Key in $BoundParameters.Keys) { $Splat[$Key] = $BoundParameters[$Key] }
    If ($Splat.ContainsKey("WhatIf") -eq $false -and (Get-OZOCallerWhatIf) -eq $true) { $Splat["WhatIf"] = $true }
    & $Command @Splat
}

Function Invoke-OZOGuardedWrapper {
    <#
        .SYNOPSIS
        Checks the path a mocked private .NET-write wrapper was given, then runs the real wrapper.
        .PARAMETER Name
        The wrapper's name; its real command was saved in $script:OZOTestRealWrappers by Register-OZOFilesTestDoubles.ps1.
        .PARAMETER BoundParameters
        The mock's $PesterBoundParameters.
    #>
    [CmdletBinding()]
    Param (
        [Parameter(Mandatory = $true)][String]$Name,
        [Parameter(Mandatory = $true)][System.Collections.IDictionary]$BoundParameters
    )
    $Real = $script:OZOTestRealWrappers[$Name]
    $Target = $null
    ForEach ($Parameter in @("Path", "LiteralPath")) {
        If ($BoundParameters.Contains($Parameter) -eq $true) { $Target = [String]$BoundParameters[$Parameter] }
    }
    Assert-OZOTestDriveDotNetPath -Path $Target
    $Splat = @{}
    ForEach ($Key in $BoundParameters.Keys) { $Splat[$Key] = $BoundParameters[$Key] }
    If ($Real.Parameters.ContainsKey("WhatIf") -eq $true -and $Splat.ContainsKey("WhatIf") -eq $false -and (Get-OZOCallerWhatIf) -eq $true) { $Splat["WhatIf"] = $true }
    & $Real.ScriptBlock @Splat
}

Function Assert-OZOTestDriveTarget {
    <#
        .SYNOPSIS
        Throws unless every Path, LiteralPath and Destination in the given bound parameters lies inside the TestDrive: drive.
        .DESCRIPTION
        Resolves each target (relative, PSDrive-qualified or provider-qualified) to a file-system path with the current location, and checks every element of each path parameter, not only the first. It requires at least one target, so a call with no target is refused.
        .PARAMETER BoundParameters
        The mocked command's $PesterBoundParameters.
    #>
    [CmdletBinding()]
    Param (
        [Parameter(Mandatory = $true)][System.Collections.IDictionary]$BoundParameters
    )
    # Collect every target from every path parameter
    $Targets = [System.Collections.Generic.List[String]]::new()
    ForEach ($Parameter in @("Path", "LiteralPath", "Destination")) {
        If ($BoundParameters.Contains($Parameter) -eq $true) {
            ForEach ($Element in @($BoundParameters[$Parameter])) { $Targets.Add([String]$Element) }
        }
    }
    # Determine if there is no target at all
    If ($Targets.Count -eq 0) {
        throw "Test safety: refused a file write with no target path"
    }
    # Get the allowed prefix, the TestDrive folder with a trailing separator
    $Root = ((Get-PSDrive -Name TestDrive -ErrorAction Stop).Root.TrimEnd("\") + "\")
    # Iterate over the targets; refuse any that is empty or doesn't resolve inside TestDrive
    ForEach ($Target in $Targets) {
        $Resolved = $null
        If ([String]::IsNullOrEmpty($Target) -eq $false) {
            Try {
                $Resolved = [System.IO.Path]::GetFullPath($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Target))
            } Catch {
                $Resolved = $null
            }
        }
        If ($null -eq $Resolved -or $Resolved.StartsWith($Root, [StringComparison]::OrdinalIgnoreCase) -eq $false) {
            throw ("Test safety: refused a file write outside TestDrive: '" + $Target + "'")
        }
    }
}
