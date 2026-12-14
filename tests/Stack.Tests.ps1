BeforeAll {
    Import-Module (Join-Path -Path $PSScriptRoot -ChildPath '../src/Lighthouse.psd1') -Force
    $script:CastingPath = Join-Path -Path $PSScriptRoot -ChildPath '../deploy/signoz/casting.yaml'
}

AfterAll {
    Remove-Module -Name Lighthouse -Force -ErrorAction SilentlyContinue
}

Describe 'Foundry casting file' {
    It 'exists and uses pinned images' {
        Test-Path -LiteralPath $script:CastingPath -PathType Leaf | Should -BeTrue

        $content = Get-Content -LiteralPath $script:CastingPath -Raw
        $content | Should -Match 'image: signoz/signoz:v0\.154\.0'
        $content | Should -Match 'image: signoz/signoz-otel-collector:v0\.144\.20'
        $content | Should -Match 'image: clickhouse/clickhouse-server:25\.12\.5'
        $content | Should -Match 'image: clickhouse/clickhouse-keeper:25\.12\.5'
        $content | Should -Match 'image: postgres:16\.16'
        $content | Should -Not -Match '(?i):latest'
    }

    It 'matches the module image references' {
        $content = Get-Content -LiteralPath $script:CastingPath -Raw
        $images = & (Get-Module -Name Lighthouse) { $script:LighthouseImageReferences.Values }

        foreach ($image in $images) {
            $content | Should -Match ([regex]::Escape('image: {0}' -f $image))
        }
    }

    It 'binds the UI to loopback and publishes only the OTLP ports on all interfaces' {
        $content = Get-Content -LiteralPath $script:CastingPath -Raw

        $content | Should -Match '127\.0\.0\.1:8080:8080'
        $content | Should -Match '0\.0\.0\.0:4317:4317'
        $content | Should -Match '0\.0\.0\.0:4318:4318'
    }
}

Describe 'Compose definition validation' {
    BeforeEach {
        $script:ValidCompose = [pscustomobject]@{
            services = [pscustomobject]@{
                'signoz-signoz-0' = [pscustomobject]@{
                    image = 'signoz/signoz:v0.154.0'
                    ports = @([pscustomobject]@{
                        host_ip   = '127.0.0.1'
                        published = '8080'
                        target    = 8080
                        protocol  = 'tcp'
                    })
                }
                ingester = [pscustomobject]@{
                    image = 'signoz/signoz-otel-collector:v0.144.20'
                    ports = @(
                        [pscustomobject]@{
                            host_ip   = '0.0.0.0'
                            published = '4317'
                            target    = 4317
                            protocol  = 'tcp'
                        }
                        [pscustomobject]@{
                            host_ip   = '0.0.0.0'
                            published = '4318'
                            target    = 4318
                            protocol  = 'tcp'
                        }
                    )
                }
                'signoz-telemetrystore-clickhouse-0-0' = [pscustomobject]@{
                    image = 'clickhouse/clickhouse-server:25.12.5'
                    ports = $null
                }
            }
        }
    }

    It 'accepts pinned images and the three published ports' {
        $summary = & (Get-Module -Name Lighthouse) {
            param($Compose)
            Test-LighthouseComposeDefinition -Compose $Compose
        } $script:ValidCompose

        $summary.Services | Should -Contain 'ingester'
        $summary.Images | Should -Contain 'signoz/signoz:v0.154.0'
        $summary.PublishedPorts.Count | Should -Be 3
    }

    It 'rejects a latest image tag' {
        $script:ValidCompose.services.ingester.image = 'signoz/signoz-otel-collector:latest'

        {
            & (Get-Module -Name Lighthouse) {
                param($Compose)
                Test-LighthouseComposeDefinition -Compose $Compose
            } $script:ValidCompose
        } | Should -Throw '*mutable image*'
    }

    It 'rejects an unexpected image' {
        $script:ValidCompose.services.ingester.image = 'example/collector:1.0.0'

        {
            & (Get-Module -Name Lighthouse) {
                param($Compose)
                Test-LighthouseComposeDefinition -Compose $Compose
            } $script:ValidCompose
        } | Should -Throw '*unexpected image*'
    }

    It 'rejects a published ClickHouse port' {
        $script:ValidCompose.services.'signoz-telemetrystore-clickhouse-0-0'.ports = @(
            [pscustomobject]@{
                host_ip   = '0.0.0.0'
                published = '8123'
                target    = 8123
                protocol  = 'tcp'
            }
        )

        {
            & (Get-Module -Name Lighthouse) {
                param($Compose)
                Test-LighthouseComposeDefinition -Compose $Compose
            } $script:ValidCompose
        } | Should -Throw '*Only 8080, 4317, and 4318*'
    }

    It 'rejects a missing required port' {
        $script:ValidCompose.services.ingester.ports = @($script:ValidCompose.services.ingester.ports[0])

        {
            & (Get-Module -Name Lighthouse) {
                param($Compose)
                Test-LighthouseComposeDefinition -Compose $Compose
            } $script:ValidCompose
        } | Should -Throw '*required port 4318*'
    }
}

Describe 'Stack command contracts' {
    It 'supports ShouldProcess on Start-LighthouseStack and Stop-LighthouseStack' {
        $commands = @(
            Get-Command -Name Start-LighthouseStack
            Get-Command -Name Stop-LighthouseStack
        )

        foreach ($command in $commands) {
            $command.Parameters.ContainsKey('WhatIf') | Should -BeTrue
            $command.Parameters.ContainsKey('Confirm') | Should -BeTrue
        }
    }

    It 'reports a missing stack as not running' {
        $result = Stop-LighthouseStack -PoursPath (Join-Path -Path $TestDrive -ChildPath 'missing')

        $result.Status | Should -Be 'NotRunning'
        $result.RemovedVolumes | Should -BeFalse
    }

    It 'defaults stack paths into the repository deploy directory' {
        $paths = & (Get-Module -Name Lighthouse) {
            [pscustomobject]@{
                Casting = Get-LighthouseDefaultCastingPath
                Pours   = Get-LighthouseDefaultPoursPath
            }
        }

        $expectedCasting = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '../deploy/signoz/casting.yaml'))
        $expectedPours = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '../deploy/signoz/pours'))

        $paths.Casting | Should -Be $expectedCasting
        $paths.Pours | Should -Be $expectedPours
    }
}
