function Get-LighthouseDefaultCastingPath {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    return Join-Path -Path $script:LighthouseRepositoryRoot -ChildPath 'deploy/signoz/casting.yaml'
}

function Get-LighthouseDefaultPoursPath {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    return Join-Path -Path $script:LighthouseRepositoryRoot -ChildPath 'deploy/signoz/pours'
}

function Get-LighthouseComposePath {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string] $PoursPath
    )

    return Join-Path -Path $PoursPath -ChildPath 'deployment/compose.yaml'
}

function Test-LighthouseDocker {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param()

    $dockerCommand = Get-Command -Name docker -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($null -eq $dockerCommand) {
        throw 'Docker is not installed or is not on PATH.'
    }

    $composeResult = Invoke-LighthouseProcess -FilePath $dockerCommand.Source `
        -ArgumentList @('compose', 'version') -IgnoreExitCode
    if ($composeResult.ExitCode -ne 0) {
        throw 'Docker Compose v2 is required. Install the Compose plugin and try again.'
    }

    $serverResult = Invoke-LighthouseProcess -FilePath $dockerCommand.Source `
        -ArgumentList @('info', '--format', '{{.ServerVersion}}') -IgnoreExitCode
    if ($serverResult.ExitCode -ne 0) {
        $detail = $serverResult.StandardError.Trim()
        throw "The Docker daemon is not reachable. Start Docker and try again. $detail"
    }

    return [pscustomobject]@{
        DockerPath     = $dockerCommand.Source
        ComposeVersion = $composeResult.StandardOutput.Trim()
        ServerVersion  = $serverResult.StandardOutput.Trim()
    }
}

function Test-LighthouseComposeDefinition {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [object] $Compose
    )

    $servicesProperty = $Compose.PSObject.Properties['services']
    if ($null -eq $servicesProperty -or $null -eq $servicesProperty.Value) {
        throw 'The generated Compose definition has no services.'
    }

    $expectedImages = @($script:LighthouseImageReferences.Values)
    $allowedPublishedPorts = @(8080, 4317, 4318)
    $requiredPublishedPorts = @(8080, 4317, 4318)
    $serviceNames = [System.Collections.Generic.List[string]]::new()
    $images = [System.Collections.Generic.List[string]]::new()
    $publishedPorts = [System.Collections.Generic.List[pscustomobject]]::new()

    foreach ($serviceProperty in $servicesProperty.Value.PSObject.Properties) {
        $serviceName = $serviceProperty.Name
        $service = $serviceProperty.Value
        $serviceNames.Add($serviceName)

        $imageProperty = $service.PSObject.Properties['image']
        if ($null -eq $imageProperty -or [string]::IsNullOrWhiteSpace($imageProperty.Value)) {
            throw "The Compose service '$serviceName' has no image."
        }
        $image = [string]$imageProperty.Value

        if ($image -match '(?i):latest(@|$)') {
            throw "The Compose service '$serviceName' uses the mutable image '$image'."
        }

        if ($image -notin $expectedImages) {
            throw "The Compose service '$serviceName' uses an unexpected image '$image'."
        }
        $images.Add($image)

        $portsProperty = $service.PSObject.Properties['ports']
        if ($null -eq $portsProperty -or $null -eq $portsProperty.Value) {
            continue
        }

        foreach ($port in @($portsProperty.Value)) {
            $publishedProperty = $port.PSObject.Properties['published']
            if ($null -eq $publishedProperty -or [string]::IsNullOrWhiteSpace([string]$publishedProperty.Value)) {
                continue
            }

            $targetProperty = $port.PSObject.Properties['target']
            $hostIpProperty = $port.PSObject.Properties['host_ip']
            $protocolProperty = $port.PSObject.Properties['protocol']
            $publishedPort = [int]$publishedProperty.Value
            if ($publishedPort -notin $allowedPublishedPorts) {
                throw "The Compose service '$serviceName' publishes port $publishedPort. Only 8080, 4317, and 4318 may be published."
            }

            $publishedPorts.Add([pscustomobject]@{
                Service   = $serviceName
                HostIp    = if ($null -eq $hostIpProperty) { '' } else { [string]$hostIpProperty.Value }
                Published = $publishedPort
                Target    = if ($null -eq $targetProperty) { 0 } else { [int]$targetProperty.Value }
                Protocol  = if ($null -eq $protocolProperty) { '' } else { [string]$protocolProperty.Value }
            })
        }
    }

    foreach ($requiredPort in $requiredPublishedPorts) {
        if ($requiredPort -notin $publishedPorts.Published) {
            throw "The generated Compose definition does not publish required port $requiredPort."
        }
    }

    return [pscustomobject]@{
        Services       = $serviceNames.ToArray()
        Images         = @($images | Select-Object -Unique)
        PublishedPorts = $publishedPorts.ToArray()
    }
}

function Get-LighthouseComposeDefinition {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [string] $ComposePath
    )

    if (-not (Test-Path -LiteralPath $ComposePath -PathType Leaf)) {
        throw "The Compose file '$ComposePath' was not found."
    }

    $dockerCommand = Get-Command -Name docker -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($null -eq $dockerCommand) {
        throw 'Docker is not installed or is not on PATH.'
    }

    $result = Invoke-LighthouseProcess -FilePath $dockerCommand.Source `
        -ArgumentList @('compose', '--file', $ComposePath, 'config', '--format', 'json')

    try {
        return $result.StandardOutput | ConvertFrom-Json -Depth 100 -ErrorAction Stop
    }
    catch {
        throw "The generated Compose file '$ComposePath' is not valid JSON-compatible YAML: $($_.Exception.Message)"
    }
}

function Wait-LighthouseStackHealth {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [string] $HealthUri,

        [ValidateRange(0, 3600)]
        [int] $TimeoutSeconds = 300,

        [ValidateRange(1, 60)]
        [int] $IntervalSeconds = 5
    )

    if ($TimeoutSeconds -lt 1) {
        return [pscustomobject]@{
            Healthy       = $false
            HealthUri     = $HealthUri
            WaitedSeconds = 0
        }
    }

    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    $lastError = $null

    do {
        try {
            $response = Invoke-WebRequest -Uri $HealthUri -TimeoutSec 10 -UseBasicParsing -ErrorAction Stop
            if ($response.StatusCode -eq 200) {
                return [pscustomobject]@{
                    Healthy       = $true
                    HealthUri     = $HealthUri
                    StatusCode    = $response.StatusCode
                    WaitedSeconds = [Math]::Round(($TimeoutSeconds - ($deadline - (Get-Date)).TotalSeconds), 0)
                }
            }
        }
        catch {
            $lastError = $_.Exception.Message
        }

        if ((Get-Date) -ge $deadline) {
            break
        }

        Write-Verbose "Waiting for '$HealthUri' to become healthy."
        Start-Sleep -Seconds $IntervalSeconds
    }
    while ((Get-Date) -lt $deadline)

    throw "The SigNoz health endpoint '$HealthUri' did not become healthy within $TimeoutSeconds seconds. $lastError"
}
