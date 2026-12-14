#Requires -Version 7.6

[CmdletBinding()]
param(
    [string] $ModulePath = (Join-Path -Path $PSScriptRoot -ChildPath '../src/Lighthouse.psd1'),

    [string] $CastingPath = (Join-Path -Path $PSScriptRoot -ChildPath '../deploy/signoz/casting.yaml'),

    [string] $CachePath = (Join-Path -Path $PSScriptRoot -ChildPath '../.build/cache'),

    [string] $PoursPath = (Join-Path -Path $PSScriptRoot -ChildPath '../.build/stack-pours')
)

$ErrorActionPreference = 'Stop'

$resolvedModulePath = (Resolve-Path -LiteralPath $ModulePath).Path
$resolvedCastingPath = (Resolve-Path -LiteralPath $CastingPath).Path
$resolvedCachePath = [System.IO.Path]::GetFullPath($CachePath)
$resolvedPoursPath = [System.IO.Path]::GetFullPath($PoursPath)

$module = Import-Module $resolvedModulePath -Force -PassThru

try {
    $foundry = & $module {
        param($CachePath)
        Get-LighthouseFoundryExecutable -CachePath $CachePath
    } $resolvedCachePath

    if (Test-Path -LiteralPath $resolvedPoursPath -PathType Container) {
        Remove-Item -LiteralPath $resolvedPoursPath -Recurse -Force
    }
    New-Item -ItemType Directory -Path $resolvedPoursPath -Force | Out-Null

    $null = & $module {
        param($FoundryPath, $CastingPath, $PoursPath)
        Invoke-LighthouseFoundry -ExecutablePath $FoundryPath -CastingPath $CastingPath `
            -PoursPath $PoursPath -Command gauge
        Invoke-LighthouseFoundry -ExecutablePath $FoundryPath -CastingPath $CastingPath `
            -PoursPath $PoursPath -Command forge
    } $foundry $resolvedCastingPath $resolvedPoursPath

    $summary = & $module {
        param($PoursPath)
        $composePath = Get-LighthouseComposePath -PoursPath $PoursPath
        $compose = Get-LighthouseComposeDefinition -ComposePath $composePath
        Test-LighthouseComposeDefinition -Compose $compose
    } $resolvedPoursPath

    Write-Output "Validated $($summary.Services.Count) services with pinned images and ports $($summary.PublishedPorts.Published -join ', ')."
}
finally {
    Remove-Module -Name Lighthouse -Force -ErrorAction SilentlyContinue
}
