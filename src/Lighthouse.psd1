@{
    RootModule           = 'Lighthouse.psm1'
    ModuleVersion        = '0.1.0'
    GUID                 = 'd2d823f4-2d6a-4a2c-aa83-9ff0598151aa'
    Author               = 'Melek Badreddine'
    CompanyName          = 'Lighthouse'
    Copyright            = '(c) 2026 Melek Badreddine. All rights reserved.'
    Description          = 'Deploy, monitor, and operate Windows and Linux hosts with OpenTelemetry and a self-hosted SigNoz stack.'
    PowerShellVersion    = '7.6'
    CompatiblePSEditions = @('Core')

    FunctionsToExport = @(
        'Get-LighthouseStatus'
        'Start-LighthouseStack'
        'Stop-LighthouseStack'
    )

    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()

    PrivateData = @{
        PSData = @{
            Tags       = @('OpenTelemetry', 'SigNoz', 'Observability', 'Monitoring', 'Linux', 'Windows')
            ProjectUri = 'https://github.com/melekbadreddine/lighthouse'
            ReleaseNotes = 'Initial module scaffold with pinned versions and collector configuration rendering.'
        }
    }
}
