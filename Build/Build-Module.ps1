param(
    [Alias('ConfigurationGateMode')]
    [ValidateSet('Manifest', 'Build', 'Publish')]
    [string] $RunMode = 'Build',

    [bool] $SignModule = ($RunMode -eq 'Publish'),

    [bool] $PublishGitHub = $true
)

Import-Module PSPublishModule -MinimumVersion '3.0.164' -Force -ErrorAction Stop

if (-not (Get-Command New-ConfigurationModule -ErrorAction Stop).Parameters.ContainsKey('HelpersOnly')) {
    throw 'Building ADEssentials requires a PSPublishModule version with New-ConfigurationModule -HelpersOnly.'
}

Invoke-ModuleBuild -ModuleName 'ADEssentials' {
    # Usual defaults as per standard module
    $Manifest = [ordered] @{
        ModuleVersion        = '1.0.X'
        # Supported PSEditions
        CompatiblePSEditions = @('Desktop', 'Core')
        # ID used to uniquely identify this module
        GUID                 = '9fc9fd61-7f11-4f4b-a527-084086f1905f'
        # Author of this module
        Author               = 'Przemyslaw Klys'
        # Company or vendor of this module
        CompanyName          = 'Evotec'
        # Copyright statement for this module
        Copyright            = "(c) 2011 - $((Get-Date).Year) Przemyslaw Klys @ Evotec. All rights reserved."
        # Description of the functionality provided by this module
        Description          = 'Helper module for Active Directory with lots of useful functions that simplify supporting Active Directory.'
        # Minimum version of the Windows PowerShell engine required by this module
        PowerShellVersion    = '5.1'
        # Private data to pass to the module specified in RootModule/ModuleToProcess. This may also contain a PSData hashtable with additional module metadata used by PowerShell.
        Tags                 = @('Windows', 'ActiveDirectory')
        #IconUri              = 'https://evotec.xyz/wp-content/uploads/2018/10/PSSharedGoods-Alternative.png'
        ProjectUri           = 'https://github.com/EvotecIT/ADEssentials'
    }
    New-ConfigurationManifest @Manifest

    New-ConfigurationModule -Type EmbeddedModule -HelpersOnly -Name 'PSSharedGoods' -Version 'Latest' -Guid Auto -VersionSource PSGallery
    New-ConfigurationModule -Type EmbeddedModule -HelpersOnly -Name 'PSWriteColor' -Version 'Latest' -Guid Auto -VersionSource PSGallery
    New-ConfigurationModule -Type RequiredModule -Name 'PSWriteHTML' -Version 1.38.0 -Guid Auto
    New-ConfigurationModule -Type RequiredModule -Name 'PSEventViewer' -Version 4.0.0 -Guid Auto

    # Report callbacks run inside nested HTML blocks. PingCastle uses a resolved executable path.
    New-ConfigurationModuleSkip -ExternalCommandCallback @(
        'Invoke-PingCastle:PingCastleExecutable'
        'Show-WinADGroupMember:Conditions'
        'Show-WinADGroupMemberOf:Conditions'
        'Show-WinADSites:Conditions'
        'Show-WinADTrust:Conditions'
    ) -IgnoreFunctionName @(
        'ConvertTo-Excel'
    ) -IgnoreModuleName @(
        'PSWriteExcel', 'ActiveDirectory', 'Microsoft.PowerShell.Security',
        'Microsoft.WSMan.Management', 'NetTCPIP', 'PowerShellGet', 'CimCmdlets'
        'DnsServer', 'DnsClient', 'DhcpServer'
    )

    $ConfigurationFormat = [ordered] @{
        RemoveComments                              = $false

        PlaceOpenBraceEnable                        = $true
        PlaceOpenBraceOnSameLine                    = $true
        PlaceOpenBraceNewLineAfter                  = $true
        PlaceOpenBraceIgnoreOneLineBlock            = $false

        PlaceCloseBraceEnable                       = $true
        PlaceCloseBraceNewLineAfter                 = $false
        PlaceCloseBraceIgnoreOneLineBlock           = $false
        PlaceCloseBraceNoEmptyLineBefore            = $true

        UseConsistentIndentationEnable              = $true
        UseConsistentIndentationKind                = 'space'
        UseConsistentIndentationPipelineIndentation = 'IncreaseIndentationAfterEveryPipeline'
        UseConsistentIndentationIndentationSize     = 4

        UseConsistentWhitespaceEnable               = $true
        UseConsistentWhitespaceCheckInnerBrace      = $true
        UseConsistentWhitespaceCheckOpenBrace       = $true
        UseConsistentWhitespaceCheckOpenParen       = $true
        UseConsistentWhitespaceCheckOperator        = $true
        UseConsistentWhitespaceCheckPipe            = $true
        UseConsistentWhitespaceCheckSeparator       = $true

        AlignAssignmentStatementEnable              = $true
        AlignAssignmentStatementCheckHashtable      = $true

        UseCorrectCasingEnable                      = $true
    }
    # format PSD1 and PSM1 files when merging into a single file
    # enable formatting is not required as Configuration is provided
    New-ConfigurationFormat -ApplyTo 'OnMergePSM1', 'OnMergePSD1' -Sort None @ConfigurationFormat
    # format PSD1 and PSM1 files within the module
    # enable formatting is required to make sure that formatting is applied (with default settings)
    New-ConfigurationFormat -ApplyTo 'DefaultPSD1', 'DefaultPSM1' -EnableFormatting -Sort None
    # when creating PSD1 use special style without comments and with only required parameters
    New-ConfigurationFormat -ApplyTo 'DefaultPSD1', 'OnMergePSD1' -PSD1Style 'Minimal'
    # configuration for documentation, at the same time it enables documentation processing
    New-ConfigurationDocumentation -Enable:$false -PathReadme 'Docs\Readme.md' -Path 'Docs'

    New-ConfigurationImportModule -ImportSelf

    # exposes specific commands only if following modules are available
    New-ConfigurationCommand -ModuleName 'ActiveDirectory'
    # DHCP reporting remains importable without RSAT so -TestMode can validate
    # the packaged module. Live collection still fails clearly at the call site.
    New-ConfigurationCommand -ModuleName 'DNSServer'

    New-ConfigurationBuild -Enable:$true -SignModule:$SignModule -MergeModuleOnBuild -MergeFunctionsFromApprovedModules -CertificateThumbprint '92E95FB58EFFA6A4A75E77A33CDD6BFE6DD30F1A'

    $newConfigurationArtefactSplat = @{
        Type                = 'Unpacked'
        Enable              = $true
        Path                = "$PSScriptRoot\..\Artefacts\Unpacked"
        ModulesPath         = "$PSScriptRoot\..\Artefacts\Unpacked\Modules"
        RequiredModulesPath = "$PSScriptRoot\..\Artefacts\Unpacked\Modules"
        AddRequiredModules  = $true
        RequiredModulesSource     = 'Download'
        RequiredModulesTool       = 'PowerShellGet'
        RequiredModulesRepository = 'PSGallery'
        CopyFiles           = @{
            #"Examples\PublishingExample\Example-ExchangeEssentials.ps1" = "RunMe.ps1"
        }
    }
    New-ConfigurationArtefact @newConfigurationArtefactSplat -CopyFilesRelative
    $newConfigurationArtefactSplat = @{
        Type                = 'Packed'
        Enable              = $true
        Path                = "$PSScriptRoot\..\Artefacts\Packed"
        ModulesPath         = "$PSScriptRoot\..\Artefacts\Packed\Modules"
        RequiredModulesPath = "$PSScriptRoot\..\Artefacts\Packed\Modules"
        AddRequiredModules  = $true
        RequiredModulesSource     = 'Download'
        RequiredModulesTool       = 'PowerShellGet'
        RequiredModulesRepository = 'PSGallery'
        CopyFiles           = @{
            #"Examples\PublishingExample\Example-ExchangeEssentials.ps1" = "RunMe.ps1"
        }
        ArtefactName        = '<ModuleName>.v<ModuleVersion>.zip'
    }
    New-ConfigurationArtefact @newConfigurationArtefactSplat

    # global options for publishing to github/psgallery
    New-ConfigurationPublish -Type PowerShellGallery -FilePath 'C:\Support\Important\PowerShellGalleryAPI.txt' -Enabled:$true
    if ($PublishGitHub) {
        New-ConfigurationPublish -Type GitHub -FilePath 'C:\Support\Important\GitHubAPI.txt' -UserName 'EvotecIT' -Enabled:$true
    }

    New-ConfigurationGate -Mode $RunMode
}
