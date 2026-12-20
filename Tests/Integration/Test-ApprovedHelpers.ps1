<#
.SYNOPSIS
    Checks the extracted ADEssentials package in a fresh PowerShell process.
.DESCRIPTION
    Limits module discovery to the package and PowerShell's built-in modules.
    Directory and SID lookups use local stubs. The registry check builds lookup tables only.
.PARAMETER ModulesPath
    Path to the extracted Modules directory.
.EXAMPLE
    pwsh -NoProfile -File ./Tests/Integration/Test-ApprovedHelpers.ps1 -ModulesPath ./Artefacts/Unpacked/Modules
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $ModulesPath
)

$ErrorActionPreference = 'Stop'
$Root = (Resolve-Path -LiteralPath $ModulesPath).ProviderPath
$OriginalPath = $env:PSModulePath
try {
    $env:PSModulePath = $Root, "$PSHOME/Modules" -join [IO.Path]::PathSeparator
    if ((Get-Module ADEssentials, PSSharedGoods, PSWriteColor) -or (Get-Module PSSharedGoods, PSWriteColor -ListAvailable)) {
        throw 'Use a fresh shell and a package without PSSharedGoods or PSWriteColor.'
    }
    if (-not ('Microsoft.ActiveDirectory.Management.ADEntity' -as [type])) {
        Add-Type 'namespace Microsoft.ActiveDirectory.Management { public class ADEntity { public string Name { get; set; } } }'
    }
    $Module = Import-Module "$Root/ADEssentials/ADEssentials.psd1" -PassThru -DisableNameChecking
    foreach ($Helper in 'Convert-Identity', 'Write-Color', 'Convert-ADSchemaToGuid', 'Get-WinADForestGUIDs') {
        if ($Module.ExportedCommands.ContainsKey($Helper)) {
            throw "Private helper was exported: $Helper"
        }
    }

    & $Module {
        $Script:QuickSearch = 'consumer'
        if ((Convert-CountryCodeToCountry -CountryCode PL) -ne 'Poland' -or
            (Convert-CountryCodeToCountry -CountryCode US) -ne 'United States' -or $Script:QuickSearch -ne 'consumer') {
            throw 'Country lookup overwrote consumer state or returned unexpected values.'
        }

        Get-PSRegistryDictionaries
        if ((Resolve-PrivateRegistry -RegistryPath 'HKUD:\Software\Example') -ne 'HKEY_DEFAULT_USER\Software\Example') {
            throw 'The registry path resolver could not use the shared dictionary.'
        }
        Get-Command Write-Color -ErrorAction Stop | Out-Null

        $Script:SidCalls = 0
        function ConvertFrom-SID {
            param($SID)
            $Script:SidCalls++
            "mock-$SID"
        }
        $TestSid = 'S-1-5-21-555-555-555-56789'
        foreach ($Attempt in 1, 2) {
            if ((Convert-Identity -Identity $TestSid) -ne "mock-$TestSid") {
                throw 'Unexpected SID result.'
            }
        }
        if ($Script:SidCalls -ne 1) {
            throw 'The second SID lookup missed the cache.'
        }

        $Script:SchemaReads = 0
        function Get-ADRootDSE {
            [PSCustomObject] @{ defaultNamingContext = 'DC=test,DC=invalid'; schemaNamingContext = 'schema'; configurationNamingContext = 'config' }
        }
        function Get-ADDomainController {
            [PSCustomObject] @{ HostName = @('mock.invalid') }
        }
        function Get-ADObject {
            param($SearchBase)
            $Script:SchemaReads++
            if ($SearchBase -eq 'schema') {
                [PSCustomObject] @{ Name = 'Example'; lDAPDisplayName = 'Example'; schemaIDGUID = [guid] '13456789-1234-1234-1234-123456789012' }
            } else {
                [PSCustomObject] @{ Name = 'Right'; displayName = 'Right'; rightsGUID = [guid] '13456789-1234-1234-1234-123456789013' }
            }
        }
        $Expected = '13456789-1234-1234-1234-123456789012'
        foreach ($Attempt in 1, 2) {
            if ((Convert-ADSchemaToGuid -SchemaName Example -AsString) -ne $Expected) {
                throw 'Unexpected schema GUID.'
            }
        }
        if ((Get-WinADForestGUIDs -Guid $Expected) -ne 'Example' -or $Script:SchemaReads -ne 2) {
            throw 'The reverse alias failed or schema and extended rights were queried more than once.'
        }
    }
    if (Get-Module PSSharedGoods, PSWriteColor) {
        throw 'A helper source was loaded at runtime.'
    }
    Write-Output "Approved helper checks passed on PowerShell $($PSVersionTable.PSVersion)."
} finally {
    $env:PSModulePath = $OriginalPath
}
