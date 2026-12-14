Import-Module (Join-Path -Path $PSScriptRoot -ChildPath '../src/Lighthouse.psd1') -Force

AfterAll {
    Remove-Module -Name Lighthouse -Force -ErrorAction SilentlyContinue
}

Describe 'Get-LighthousePlatform' {
    InModuleScope Lighthouse {
        It 'maps Linux amd64 to systemd defaults' {
            $platform = Get-LighthousePlatform -OS linux -Architecture amd64

            $platform.OS | Should -Be 'linux'
            $platform.Architecture | Should -Be 'amd64'
            $platform.IsLinux | Should -BeTrue
            $platform.IsWindows | Should -BeFalse
            $platform.ServiceName | Should -Be 'lighthouse-otel-collector'
            $platform.ConfigPath | Should -Be '/etc/lighthouse/collector.yaml'
            $platform.StateDirectory | Should -Be '/var/lib/lighthouse/state'
            $platform.ServiceUnitPath | Should -Be '/etc/systemd/system/lighthouse-otel-collector.service'
            $platform.ExecutableName | Should -Be 'otelcol-contrib'
        }

        It 'maps Windows arm64 to Windows service defaults' {
            $platform = Get-LighthousePlatform -OS windows -Architecture arm64

            $platform.OS | Should -Be 'windows'
            $platform.Architecture | Should -Be 'arm64'
            $platform.IsWindows | Should -BeTrue
            $platform.IsLinux | Should -BeFalse
            $platform.ServiceName | Should -Be 'LighthouseOtelCollector'
            $platform.ConfigPath | Should -Be 'C:\ProgramData\Lighthouse\config.yaml'
            $platform.StateDirectory | Should -Be 'C:\ProgramData\Lighthouse\state'
            $platform.ServiceUnitPath | Should -BeNullOrEmpty
            $platform.ExecutableName | Should -Be 'otelcol-contrib.exe'
        }

        It 'rejects an unsupported operating system' {
            { Get-LighthousePlatform -OS darwin -Architecture amd64 } | Should -Throw
        }

        It 'rejects an unsupported architecture' {
            { Get-LighthousePlatform -OS linux -Architecture x86 } | Should -Throw
        }

        It 'returns a pinned collector asset for each platform' {
            foreach ($os in @('linux', 'windows')) {
                foreach ($architecture in @('amd64', 'arm64')) {
                    $asset = Get-LighthouseCollectorAsset -OS $os -Architecture $architecture
                    $asset.FileName | Should -Match $os
                    $asset.Sha256 | Should -Match '^[a-f0-9]{64}$'
                }
            }
        }

        It 'returns a pinned Foundry asset for each platform' {
            foreach ($os in @('linux', 'windows')) {
                foreach ($architecture in @('amd64', 'arm64')) {
                    $asset = Get-LighthouseFoundryAsset -OS $os -Architecture $architecture
                    $asset.FileName | Should -Match $os
                    $asset.Sha256 | Should -Match '^[a-f0-9]{64}$'
                }
            }
        }
    }
}
