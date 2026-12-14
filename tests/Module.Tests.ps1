BeforeAll {
    $script:ModulePath = Join-Path -Path $PSScriptRoot -ChildPath '../src/Lighthouse.psd1'
    Import-Module $script:ModulePath -Force
}

AfterAll {
    Remove-Module -Name Lighthouse -Force -ErrorAction SilentlyContinue
}

Describe 'Lighthouse module manifest' {
    It 'is a valid module manifest' {
        { Test-ModuleManifest -Path $script:ModulePath -ErrorAction Stop } | Should -Not -Throw
    }

    It 'requires PowerShell 7.6' {
        $manifest = Test-ModuleManifest -Path $script:ModulePath
        $manifest.PowerShellVersion | Should -Be ([version]'7.6')
    }

    It 'exports the stack and status commands' {
        $commands = Get-Command -Module Lighthouse
        $commands.Name | Should -Contain 'Get-LighthouseStatus'
        $commands.Name | Should -Contain 'Start-LighthouseStack'
        $commands.Name | Should -Contain 'Stop-LighthouseStack'
    }

    It 'returns module, platform, and pinned version status' {
        $status = Get-LighthouseStatus

        $status.Module.Name | Should -Be 'Lighthouse'
        $status.Module.Version | Should -Be '0.1.0'
        $status.Platform.OS | Should -BeIn @('linux', 'windows')
        $status.Versions.SigNoz | Should -Be 'v0.154.0'
        $status.Versions.Foundry | Should -Be 'v0.5.0'
        $status.Versions.CollectorContrib | Should -Be '0.167.0'
        $status.Stack | Should -BeNullOrEmpty
        $status.Agent | Should -BeNullOrEmpty
        $status.Data | Should -BeNullOrEmpty
    }
}
