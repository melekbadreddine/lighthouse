function Resolve-LighthouseOtlpEndpoint {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [string] $Endpoint
    )

    $candidate = $Endpoint.Trim()
    if ([string]::IsNullOrWhiteSpace($candidate)) {
        throw 'The OTLP endpoint cannot be empty.'
    }

    if ($candidate -notmatch '^[a-zA-Z][a-zA-Z0-9+.-]*://') {
        $candidate = 'http://{0}' -f $candidate
    }

    $uri = $null
    if (-not [System.Uri]::TryCreate($candidate, [System.UriKind]::Absolute, [ref] $uri)) {
        throw "The OTLP endpoint '$Endpoint' is not a valid URI."
    }

    if ($uri.Scheme -notin @('http', 'https')) {
        throw "The OTLP endpoint '$Endpoint' must use http or https."
    }

    if (-not [string]::IsNullOrEmpty($uri.UserInfo)) {
        throw 'The OTLP endpoint must not contain credentials.'
    }

    if (-not [string]::IsNullOrEmpty($uri.Query) -or -not [string]::IsNullOrEmpty($uri.Fragment)) {
        throw 'The OTLP endpoint must not contain a query string or fragment.'
    }

    if (-not [string]::IsNullOrEmpty($uri.AbsolutePath) -and $uri.AbsolutePath -ne '/') {
        throw 'The OTLP endpoint must not contain a path. Use the gRPC host and port only.'
    }

    $port = if ($uri.IsDefaultPort -or $uri.Port -le 0) { 4317 } else { $uri.Port }
    $hostName = $uri.Host
    if ($hostName.Contains(':') -and -not $hostName.StartsWith('[')) {
        $hostName = '[{0}]' -f $hostName
    }

    return [pscustomobject]@{
        Endpoint = '{0}:{1}' -f $hostName, $port
        Host     = $uri.Host
        Port     = $port
        Scheme   = $uri.Scheme
        Insecure = $uri.Scheme -eq 'http'
    }
}

function ConvertTo-LighthouseYamlSingleQuoted {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string] $Value
    )

    return "'{0}'" -f $Value.Replace("'", "''")
}

function ConvertTo-LighthouseFileLogReceiver {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [string[]] $LogFiles
    )

    if ($null -eq $LogFiles -or $LogFiles.Count -eq 0) {
        return ''
    }

    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.Add('  filelog:')
    $lines.Add('    include:')

    foreach ($logFile in $LogFiles) {
        if ([string]::IsNullOrWhiteSpace($logFile)) {
            throw 'Log file paths cannot be empty.'
        }
        if ($logFile -match '[\r\n]') {
            throw "Log file path '$logFile' contains a newline."
        }
        if (-not [System.IO.Path]::IsPathRooted($logFile)) {
            throw "Log file path '$logFile' must be absolute."
        }
        $lines.Add('      - {0}' -f (ConvertTo-LighthouseYamlSingleQuoted -Value $logFile))
    }

    $lines.Add('    start_at: end')
    $lines.Add('    storage: file_storage')
    $lines.Add('    include_file_path: true')
    $lines.Add('    include_file_name: false')

    return $lines -join [Environment]::NewLine
}

function ConvertTo-LighthouseCollectorConfig {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('linux', 'windows')]
        [string] $OS,

        [Parameter(Mandatory)]
        [string] $HostName,

        [Parameter(Mandatory)]
        [string] $Environment,

        [Parameter(Mandatory)]
        [string] $OtlpEndpoint,

        [AllowEmptyCollection()]
        [string[]] $LogFiles = @(),

        [string] $StateDirectory,

        [string] $HealthCheckEndpoint = '127.0.0.1:13133'
    )

    if ($HostName -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,252}$') {
        throw "Host name '$HostName' is not valid. Use letters, digits, dots, underscores, and hyphens."
    }

    if ($Environment -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$') {
        throw "Environment '$Environment' is not valid. Use letters, digits, dots, underscores, and hyphens."
    }

    if ([string]::IsNullOrWhiteSpace($StateDirectory)) {
        $platform = Get-LighthousePlatform -OS $OS
        $StateDirectory = $platform.StateDirectory
    }

    if ($StateDirectory -match '[\r\n]') {
        throw 'The state directory must not contain a newline.'
    }

    if ([string]::IsNullOrWhiteSpace($HealthCheckEndpoint) -or $HealthCheckEndpoint -match '[\s]') {
        throw 'The health check endpoint must be a non-empty host and port without whitespace.'
    }

    if ($OS -eq 'windows' -and $LogFiles.Count -gt 0) {
        throw 'LogFiles is only supported for Linux agents. Windows uses the Application, System, and Security event logs.'
    }

    $resolvedEndpoint = Resolve-LighthouseOtlpEndpoint -Endpoint $OtlpEndpoint

    $fileLogReceiver = ''
    $logReceiverSuffix = ''
    if ($OS -eq 'linux' -and $LogFiles.Count -gt 0) {
        $fileLogReceiver = ConvertTo-LighthouseFileLogReceiver -LogFiles $LogFiles
        $logReceiverSuffix = ', filelog'
    }

    $templatePath = Join-Path -Path (Join-Path -Path $script:LighthouseModuleRoot -ChildPath 'Templates') -ChildPath "collector-$OS.yaml"
    if (-not (Test-Path -LiteralPath $templatePath -PathType Leaf)) {
        throw "Collector template '$templatePath' was not found."
    }

    $config = Get-Content -LiteralPath $templatePath -Raw
    $replacements = [ordered]@{
        '__HOST_NAME__'            = ConvertTo-LighthouseYamlSingleQuoted -Value $HostName
        '__ENVIRONMENT__'          = ConvertTo-LighthouseYamlSingleQuoted -Value $Environment
        '__OTLP_ENDPOINT__'        = ConvertTo-LighthouseYamlSingleQuoted -Value $resolvedEndpoint.Endpoint
        '__OTLP_INSECURE__'        = $resolvedEndpoint.Insecure.ToString().ToLowerInvariant()
        '__STATE_DIRECTORY__'      = ConvertTo-LighthouseYamlSingleQuoted -Value $StateDirectory
        '__HEALTH_CHECK_ENDPOINT__' = ConvertTo-LighthouseYamlSingleQuoted -Value $HealthCheckEndpoint
        '__FILELOG_RECEIVER__'     = $fileLogReceiver
        '__LOG_RECEIVER_SUFFIX__'  = $logReceiverSuffix
    }

    foreach ($replacement in $replacements.GetEnumerator()) {
        $config = $config.Replace($replacement.Key, $replacement.Value)
    }

    if ($config -match '__[A-Z0-9_]+__') {
        throw 'The collector template contains unresolved placeholders.'
    }

    return $config
}
