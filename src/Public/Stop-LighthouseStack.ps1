function Stop-LighthouseStack {
    <#
    .SYNOPSIS
        Stops the Lighthouse SigNoz stack.

    .DESCRIPTION
        Uses Docker Compose to stop and remove the running stack containers and network.
        Telemetry volumes are retained unless -RemoveVolumes is specified.

        The command is idempotent. If the generated Compose file does not exist, it reports
        that the stack is not running and succeeds.

    .PARAMETER PoursPath
        Directory containing the Foundry-generated deployment. Defaults to
        deploy/signoz/pours in the Lighthouse repository.

    .PARAMETER RemoveVolumes
        Delete the ClickHouse, PostgreSQL, and Keeper volumes. This permanently deletes
        all telemetry and configuration data.

    .PARAMETER TimeoutSeconds
        Seconds to wait for each container to stop.

    .EXAMPLE
        Stop-LighthouseStack

    .EXAMPLE
        Stop-LighthouseStack -RemoveVolumes -Confirm

    .EXAMPLE
        Stop-LighthouseStack -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
    [OutputType([pscustomobject])]
    param(
        [string] $PoursPath,

        [switch] $RemoveVolumes,

        [ValidateRange(0, 600)]
        [int] $TimeoutSeconds = 60
    )

    if ([string]::IsNullOrWhiteSpace($PoursPath)) {
        $PoursPath = Get-LighthouseDefaultPoursPath
    }

    $resolvedPoursPath = [System.IO.Path]::GetFullPath($PoursPath)
    $composePath = Get-LighthouseComposePath -PoursPath $resolvedPoursPath

    if (-not (Test-Path -LiteralPath $composePath -PathType Leaf)) {
        return [pscustomobject]@{
            Status         = 'NotRunning'
            ComposePath    = $composePath
            RemovedVolumes = $false
        }
    }

    $action = if ($RemoveVolumes) {
        'Stop the SigNoz stack and permanently delete its volumes'
    }
    else {
        'Stop the SigNoz stack'
    }

    if (-not $PSCmdlet.ShouldProcess($composePath, $action)) {
        return
    }

    $docker = Test-LighthouseDocker
    $arguments = @(
        'compose'
        '--file', $composePath
        'down'
        '--remove-orphans'
        '--timeout', [string]$TimeoutSeconds
    )
    if ($RemoveVolumes) {
        $arguments += '--volumes'
        Write-Warning 'Telemetry volumes will be permanently deleted.'
    }

    $result = Invoke-LighthouseProcess -FilePath $docker.DockerPath -ArgumentList $arguments
    if (-not [string]::IsNullOrWhiteSpace($result.StandardOutput)) {
        Write-Verbose $result.StandardOutput.TrimEnd()
    }
    if (-not [string]::IsNullOrWhiteSpace($result.StandardError)) {
        Write-Verbose $result.StandardError.TrimEnd()
    }

    return [pscustomobject]@{
        Status         = 'Stopped'
        ComposePath    = $composePath
        RemovedVolumes = [bool]$RemoveVolumes
    }
}
