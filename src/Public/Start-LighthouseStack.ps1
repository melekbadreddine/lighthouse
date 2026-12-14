function Start-LighthouseStack {
    <#
    .SYNOPSIS
        Deploys the pinned SigNoz stack with SigNoz Foundry and waits for it to become healthy.

    .DESCRIPTION
        Validates Docker and Docker Compose, downloads the pinned Foundry release, forges the
        Compose deployment from the casting file, verifies that every image is pinned and that
        only ports 8080, 4317, and 4318 are published, and then deploys the stack.

        The command is idempotent. Re-running it regenerates the Foundry output and reconciles
        the running stack without deleting telemetry volumes.

    .PARAMETER CastingPath
        Path to the Foundry casting file. Defaults to deploy/signoz/casting.yaml in the
        Lighthouse repository.

    .PARAMETER PoursPath
        Directory where Foundry writes the generated deployment. Defaults to
        deploy/signoz/pours in the Lighthouse repository.

    .PARAMETER CachePath
        Directory used to cache the verified Foundry archive.

    .PARAMETER FoundryPath
        Use an existing foundryctl binary instead of downloading the pinned release.

    .PARAMETER TimeoutSeconds
        Seconds to wait for the SigNoz health endpoint. Set to 0 or use -NoWait to skip.

    .PARAMETER NoWait
        Deploy the stack without waiting for the SigNoz health endpoint.

    .EXAMPLE
        Start-LighthouseStack

    .EXAMPLE
        Start-LighthouseStack -WhatIf

    .EXAMPLE
        Start-LighthouseStack -TimeoutSeconds 600
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
    [OutputType([pscustomobject])]
    param(
        [string] $CastingPath,

        [string] $PoursPath,

        [string] $CachePath,

        [string] $FoundryPath,

        [ValidateRange(0, 3600)]
        [int] $TimeoutSeconds = 300,

        [switch] $NoWait
    )

    if ([string]::IsNullOrWhiteSpace($CastingPath)) {
        $CastingPath = Get-LighthouseDefaultCastingPath
    }
    if ([string]::IsNullOrWhiteSpace($PoursPath)) {
        $PoursPath = Get-LighthouseDefaultPoursPath
    }

    $resolvedCastingPath = [System.IO.Path]::GetFullPath($CastingPath)
    $resolvedPoursPath = [System.IO.Path]::GetFullPath($PoursPath)

    if (-not (Test-Path -LiteralPath $resolvedCastingPath -PathType Leaf)) {
        throw "The Foundry casting file '$resolvedCastingPath' was not found."
    }

    if (-not $PSCmdlet.ShouldProcess($resolvedCastingPath, 'Start the SigNoz stack with Foundry')) {
        return
    }

    $docker = Test-LighthouseDocker
    Write-Verbose "Using Docker $($docker.ServerVersion) and $($docker.ComposeVersion)."

    if ([string]::IsNullOrWhiteSpace($FoundryPath)) {
        $foundryExecutable = Get-LighthouseFoundryExecutable -CachePath $CachePath
    }
    else {
        $resolvedFoundryPath = (Resolve-Path -LiteralPath $FoundryPath -ErrorAction Stop).Path
        if (-not (Test-Path -LiteralPath $resolvedFoundryPath -PathType Leaf)) {
            throw "The Foundry executable '$resolvedFoundryPath' was not found."
        }
        $null = Confirm-LighthouseFoundryVersion -ExecutablePath $resolvedFoundryPath
        $foundryExecutable = $resolvedFoundryPath
    }

    if (-not (Test-Path -LiteralPath $resolvedPoursPath -PathType Container)) {
        New-Item -ItemType Directory -Path $resolvedPoursPath -Force | Out-Null
    }

    Write-Verbose 'Validating Foundry prerequisites.'
    $null = Invoke-LighthouseFoundry -ExecutablePath $foundryExecutable `
        -CastingPath $resolvedCastingPath -PoursPath $resolvedPoursPath -Command gauge

    Write-Verbose 'Generating the Compose deployment.'
    $null = Invoke-LighthouseFoundry -ExecutablePath $foundryExecutable `
        -CastingPath $resolvedCastingPath -PoursPath $resolvedPoursPath -Command forge

    $composePath = Get-LighthouseComposePath -PoursPath $resolvedPoursPath
    $composeDefinition = Get-LighthouseComposeDefinition -ComposePath $composePath
    $composeSummary = Test-LighthouseComposeDefinition -Compose $composeDefinition

    Write-Verbose 'Deploying the generated Compose stack.'
    $null = Invoke-LighthouseFoundry -ExecutablePath $foundryExecutable `
        -CastingPath $resolvedCastingPath -PoursPath $resolvedPoursPath -Command cast `
        -AdditionalArguments @('--no-gauge', '--no-forge')

    $uiBinding = $composeSummary.PublishedPorts |
        Where-Object { $_.Target -eq 8080 } |
        Select-Object -First 1
    $uiHost = '127.0.0.1'
    if (-not [string]::IsNullOrWhiteSpace($uiBinding.HostIp) -and
        $uiBinding.HostIp -notin @('0.0.0.0', '::', '[::]')) {
        $uiHost = $uiBinding.HostIp
    }
    if ($uiHost.Contains(':') -and -not $uiHost.StartsWith('[')) {
        $uiHost = '[{0}]' -f $uiHost
    }
    $uiUrl = 'http://{0}:{1}' -f $uiHost, $uiBinding.Published

    $health = $null
    if (-not $NoWait -and $TimeoutSeconds -gt 0) {
        $health = Wait-LighthouseStackHealth -HealthUri ('{0}/api/v1/health' -f $uiUrl) `
            -TimeoutSeconds $TimeoutSeconds
    }

    return [pscustomobject]@{
        Status         = 'Running'
        UiUrl          = $uiUrl
        OtlpGrpcPort   = 4317
        OtlpHttpPort   = 4318
        CastingPath    = $resolvedCastingPath
        PoursPath      = $resolvedPoursPath
        ComposePath    = $composePath
        FoundryPath    = $foundryExecutable
        DockerVersion  = $docker.ServerVersion
        ComposeVersion = $docker.ComposeVersion
        Services       = $composeSummary.Services
        Images         = $composeSummary.Images
        PublishedPorts = $composeSummary.PublishedPorts
        Health         = $health
    }
}
