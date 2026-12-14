#Requires -Version 7.6

[CmdletBinding()]
param(
    [string] $ModulePath = (Join-Path -Path $PSScriptRoot -ChildPath '../src/Lighthouse.psd1'),

    [string] $CachePath = (Join-Path -Path $PSScriptRoot -ChildPath '../.build/cache')
)

$ErrorActionPreference = 'Stop'

$resolvedModulePath = (Resolve-Path -LiteralPath $ModulePath).Path
$resolvedCachePath = [System.IO.Path]::GetFullPath($CachePath)
$module = Import-Module $resolvedModulePath -Force -PassThru

$temporaryRoot = Join-Path -Path ([System.IO.Path]::GetTempPath()) -ChildPath "lighthouse-collector-config-$([guid]::NewGuid().ToString('N'))"
New-Item -ItemType Directory -Path $temporaryRoot -Force | Out-Null

try {
    $platform = & $module { Get-LighthousePlatform }
    $configPath = Join-Path -Path $temporaryRoot -ChildPath 'collector.yaml'

    $configuration = & $module {
        param($OS)
        $logFiles = if ($OS -eq 'linux') { @('/var/log/syslog', '/var/log/auth.log') } else { @() }
        ConvertTo-LighthouseCollectorConfig -OS $OS -HostName 'ci-collector' -Environment 'ci' -OtlpEndpoint 'http://127.0.0.1:4317' -LogFiles $logFiles
    } $platform.OS

    Set-Content -LiteralPath $configPath -Value $configuration -Encoding utf8NoBOM

    $archive = & $module {
        param($CachePath)
        Get-LighthouseCollectorArchive -CachePath $CachePath
    } $resolvedCachePath

    $extractPath = Join-Path -Path $temporaryRoot -ChildPath 'collector'
    & $module {
        param($ArchivePath, $DestinationPath)
        Expand-LighthouseArchive -Path $ArchivePath -DestinationPath $DestinationPath
    } $archive.FullName $extractPath

    $executable = Get-ChildItem -LiteralPath $extractPath -Filter $platform.ExecutableName -Recurse -File |
        Select-Object -First 1

    if ($null -eq $executable) {
        throw "The collector executable '$($platform.ExecutableName)' was not found in '$extractPath'."
    }

    if (-not $IsWindows) {
        & chmod '+x' $executable.FullName
        if ($LASTEXITCODE -ne 0) {
            throw "Failed to make '$($executable.FullName)' executable."
        }
    }

    Write-Output "Validating '$configPath' with '$($executable.FullName)'."
    & $executable.FullName validate --config $configPath

    if ($LASTEXITCODE -ne 0) {
        throw "Collector configuration validation failed with exit code $LASTEXITCODE."
    }

    Write-Output 'Collector configuration is valid.'
}
finally {
    Remove-Item -LiteralPath $temporaryRoot -Recurse -Force -ErrorAction SilentlyContinue
}
