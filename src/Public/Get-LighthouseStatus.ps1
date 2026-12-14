function Get-LighthouseStatus {
    <#
    .SYNOPSIS
        Returns the current Lighthouse module, platform, and pinned version information.

    .DESCRIPTION
        Returns a structured status object. Stack, agent, and telemetry sections are populated
        by later implementation phases and are currently returned as null.

    .EXAMPLE
        Get-LighthouseStatus | Format-List
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param()

    $platform = Get-LighthousePlatform

    return [pscustomobject]@{
        Module   = [pscustomobject]@{
            Name    = 'Lighthouse'
            Version = $script:LighthouseVersions.Module
            Path    = $script:LighthouseModuleRoot
        }
        Platform = $platform
        Versions = [pscustomobject]$script:LighthouseVersions
        Stack    = $null
        Agent    = $null
        Data     = $null
    }
}
