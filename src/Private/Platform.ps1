function Get-LighthouseCollectorAsset {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('linux', 'windows')]
        [string] $OS,

        [Parameter(Mandatory)]
        [ValidateSet('amd64', 'arm64')]
        [string] $Architecture
    )

    $key = '{0}-{1}' -f $OS, $Architecture
    if (-not $script:LighthouseCollectorAssets.ContainsKey($key)) {
        throw "No OpenTelemetry Collector asset is pinned for '$key'."
    }

    return $script:LighthouseCollectorAssets[$key]
}

function Get-LighthouseFoundryAsset {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('linux', 'windows')]
        [string] $OS,

        [Parameter(Mandatory)]
        [ValidateSet('amd64', 'arm64')]
        [string] $Architecture
    )

    $key = '{0}-{1}' -f $OS, $Architecture
    if (-not $script:LighthouseFoundryAssets.ContainsKey($key)) {
        throw "No Foundry asset is pinned for '$key'."
    }

    return $script:LighthouseFoundryAssets[$key]
}

function Get-LighthousePlatform {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [ValidateSet('linux', 'windows')]
        [string] $OS,

        [ValidateSet('amd64', 'arm64')]
        [string] $Architecture
    )

    if ([string]::IsNullOrWhiteSpace($OS)) {
        if ($IsWindows) {
            $OS = 'windows'
        }
        elseif ($IsLinux) {
            $OS = 'linux'
        }
        else {
            throw 'Lighthouse agents support Linux and Windows only.'
        }
    }

    if ([string]::IsNullOrWhiteSpace($Architecture)) {
        $runtimeArchitecture = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture
        switch ($runtimeArchitecture) {
            'X64' {
                $Architecture = 'amd64'
            }
            'Arm64' {
                $Architecture = 'arm64'
            }
            default {
                throw "Unsupported CPU architecture '$runtimeArchitecture'."
            }
        }
    }

    if ($OS -eq 'windows') {
        $serviceName = 'LighthouseOtelCollector'
        $installDirectory = 'C:\Program Files\Lighthouse\Collector'
        $configPath = 'C:\ProgramData\Lighthouse\config.yaml'
        $stateDirectory = 'C:\ProgramData\Lighthouse\state'
        $serviceUnitPath = $null
        $executableName = 'otelcol-contrib.exe'
    }
    else {
        $serviceName = 'lighthouse-otel-collector'
        $installDirectory = '/usr/local/lib/lighthouse'
        $configPath = '/etc/lighthouse/collector.yaml'
        $stateDirectory = '/var/lib/lighthouse/state'
        $serviceUnitPath = '/etc/systemd/system/lighthouse-otel-collector.service'
        $executableName = 'otelcol-contrib'
    }

    return [pscustomobject]@{
        OS               = $OS
        Architecture     = $Architecture
        ServiceName      = $serviceName
        InstallDirectory = $installDirectory
        ConfigPath       = $configPath
        StateDirectory   = $stateDirectory
        ServiceUnitPath  = $serviceUnitPath
        ExecutableName   = $executableName
        IsWindows        = $OS -eq 'windows'
        IsLinux          = $OS -eq 'linux'
    }
}
