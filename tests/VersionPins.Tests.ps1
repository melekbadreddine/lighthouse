Import-Module (Join-Path -Path $PSScriptRoot -ChildPath '../src/Lighthouse.psd1') -Force

AfterAll {
    Remove-Module -Name Lighthouse -Force -ErrorAction SilentlyContinue
}

Describe 'Pinned versions and assets' {
    InModuleScope Lighthouse {
        It 'pins every runtime component to an exact version' {
            $script:LighthouseVersions.Module | Should -Be '0.1.0'
            $script:LighthouseVersions.SigNoz | Should -Be 'v0.154.0'
            $script:LighthouseVersions.SigNozCollector | Should -Be 'v0.144.20'
            $script:LighthouseVersions.Foundry | Should -Be 'v0.5.0'
            $script:LighthouseVersions.ClickHouse | Should -Be '25.12.5'
            $script:LighthouseVersions.Postgres | Should -Be '16.16'
            $script:LighthouseVersions.CollectorContrib | Should -Be '0.167.0'
            $script:LighthouseVersions.PowerShell | Should -Be '7.6.11'
        }

        It 'pins every container image reference' {
            $script:LighthouseImageReferences.Signoz | Should -Be 'signoz/signoz:v0.154.0'
            $script:LighthouseImageReferences.Ingester | Should -Be 'signoz/signoz-otel-collector:v0.144.20'
            $script:LighthouseImageReferences.TelemetryStore | Should -Be 'clickhouse/clickhouse-server:25.12.5'
            $script:LighthouseImageReferences.TelemetryKeeper | Should -Be 'clickhouse/clickhouse-keeper:25.12.5'
            $script:LighthouseImageReferences.MetaStore | Should -Be 'postgres:16.16'

            foreach ($image in $script:LighthouseImageReferences.Values) {
                $image | Should -Not -Match '(?i):latest(@|$)'
            }
        }

        It 'never references latest or a moving branch' {
            foreach ($version in $script:LighthouseVersions.Values) {
                $version | Should -Not -Match '(?i)latest|master|main'
            }

            foreach ($asset in $script:LighthouseCollectorAssets.Values) {
                $asset.FileName | Should -Not -Match '(?i)latest'
            }

            foreach ($asset in $script:LighthouseFoundryAssets.Values) {
                $asset.FileName | Should -Not -Match '(?i)latest'
            }
        }

        It 'provides collector assets for Linux and Windows on amd64 and arm64' {
            foreach ($key in @('linux-amd64', 'linux-arm64', 'windows-amd64', 'windows-arm64')) {
                $script:LighthouseCollectorAssets.ContainsKey($key) | Should -BeTrue
                $asset = $script:LighthouseCollectorAssets[$key]
                $asset.FileName | Should -Match '0\.167\.0'
                $asset.Sha256 | Should -Match '^[a-f0-9]{64}$'
                $asset.Executable | Should -Not -BeNullOrEmpty
            }
        }

        It 'provides Foundry assets for Linux and Windows on amd64 and arm64' {
            foreach ($key in @('linux-amd64', 'linux-arm64', 'windows-amd64', 'windows-arm64')) {
                $script:LighthouseFoundryAssets.ContainsKey($key) | Should -BeTrue
                $asset = $script:LighthouseFoundryAssets[$key]
                $asset.FileName | Should -Match 'foundry_'
                $asset.Sha256 | Should -Match '^[a-f0-9]{64}$'
            }
        }

        It 'provides pinned PowerShell assets used by CI' {
            foreach ($key in @('linux-x64', 'linux-arm64', 'win-x64', 'win-arm64')) {
                $script:LighthousePowerShellAssets.ContainsKey($key) | Should -BeTrue
                $script:LighthousePowerShellAssets[$key].Sha256 | Should -Match '^[a-f0-9]{64}$'
            }
        }
    }
}
