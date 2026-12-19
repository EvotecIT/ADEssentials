BeforeAll {
    . "$PSScriptRoot/../Public/Test-DNSNameServers.ps1"

    function Get-ADDomainController {
        [CmdletBinding()]
        param($Server, $Filter)
        if ($FailDirectory) {
            throw 'Directory query failed'
        }
        if ($Server -ne 'example.test' -or $Filter -ne 'IsReadOnly -eq $false') {
            throw 'Unexpected directory query'
        }
        foreach ($Controller in $Controllers) {
            [pscustomobject]@{ HostName = $Controller }
        }
    }

    function Get-DnsServerResourceRecord {
        [CmdletBinding()]
        param($ZoneName, $ComputerName, $RRType)
        if ($ZoneName -ne 'example.test' -or $ComputerName -ne 'dc1.example.test' -or $RRType -ne 'NS') {
            throw 'Unexpected DNS query'
        }
        if ($FailQuery) {
            throw 'DNS query failed'
        }
        [pscustomobject]@{ HostName = 'child'; RecordData = @{ NameServer = 'delegated.example.test.' } }
        foreach ($Record in $Records) {
            [pscustomobject]@{ HostName = '@'; RecordData = @{ NameServer = $Record } }
        }
    }
}

Describe 'Primary zone name servers' {
    BeforeEach {
        $Controllers = 'dc1.example.test', 'dc2.example.test'
        $FailQuery = $false
        $FailDirectory = $false
    }

    It 'compares only apex names and tolerates case, ordering, duplicates and optional trailing dots' {
        $Records = 'DC2.EXAMPLE.TEST', 'dc1.example.test.', 'dc1.example.test'
        $Result = Test-DNSNameServers -Domain example.test -DomainController dc1.example.test
        $Result.Status | Should -BeTrue
        $Result.NameServers.Count | Should -Be 2
    }

    It 'rejects <Reason> name servers' -ForEach @(
        @{ Reason = 'missing'; Records = @('dc1.example.test.') }
        @{ Reason = 'additional'; Records = @('dc1.example.test.', 'dc2.example.test.', 'dc3.example.test.') }
        @{ Reason = 'substituted'; Records = @('dc1.example.test.', 'dc3.example.test.') }
        @{ Reason = 'absent'; Records = @() }
    ) {
        $Result = Test-DNSNameServers -Domain example.test -DomainController dc1.example.test
        $Result.Status | Should -BeFalse
        $Result.Comment | Should -Not -BeNullOrEmpty
    }

    It 'never treats two empty query results as a healthy zone' {
        $Controllers = @()
        $Records = @()
        (Test-DNSNameServers -Domain example.test -DomainController dc1.example.test).Status | Should -BeFalse
    }

    It 'accepts one exact match' {
        $Controllers = @('dc1.example.test')
        $Records = @('dc1.example.test.')
        (Test-DNSNameServers -Domain example.test -DomainController dc1.example.test).Status | Should -BeTrue
    }

    It 'reports the directory query error when controller discovery fails' {
        $FailDirectory = $true
        $Result = Test-DNSNameServers -Domain example.test -DomainController dc1.example.test
        $Result.Status | Should -BeFalse
        $Result.Comment | Should -Be 'Directory query failed'
    }

    It 'reports the original query error' {
        $FailQuery = $true
        $Result = Test-DNSNameServers -Domain example.test -DomainController dc1.example.test
        $Result.Status | Should -BeFalse
        $Result.Comment | Should -Be 'DNS query failed'
    }
}
