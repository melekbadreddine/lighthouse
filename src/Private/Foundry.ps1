function Confirm-LighthouseFoundryVersion {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string] $ExecutablePath,

        [string] $Version = $script:LighthouseVersions.Foundry
    )

    $versionResult = Invoke-LighthouseProcess -FilePath $ExecutablePath -ArgumentList @('version') -IgnoreExitCode
    if ($versionResult.ExitCode -ne 0) {
        throw "Foundry at '$ExecutablePath' could not report its version: $($versionResult.StandardError.Trim())"
    }

    if (($versionResult.StandardOutput + $versionResult.StandardError) -notmatch [regex]::Escape($Version)) {
        throw "Foundry at '$ExecutablePath' is not the pinned version '$Version'."
    }

    return $Version
}

function Get-LighthouseFoundryExecutable {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [string] $CachePath,

        [switch] $Force
    )

    $platform = Get-LighthousePlatform
    $version = $script:LighthouseVersions.Foundry
    $archive = Get-LighthouseFoundryArchive -CachePath $CachePath -Force:$Force
    $cacheDirectory = Split-Path -Path $archive.FullName -Parent
    $extractRoot = Join-Path -Path $cacheDirectory -ChildPath (
        'foundry-{0}-{1}-{2}' -f $version, $platform.OS, $platform.Architecture
    )
    $executableName = if ($platform.IsWindows) { 'foundryctl.exe' } else { 'foundryctl' }

    if ($Force -and (Test-Path -LiteralPath $extractRoot -PathType Container)) {
        Remove-Item -LiteralPath $extractRoot -Recurse -Force
    }

    $executable = $null
    if (Test-Path -LiteralPath $extractRoot -PathType Container) {
        $executable = Get-ChildItem -LiteralPath $extractRoot -Filter $executableName -Recurse -File |
            Select-Object -First 1
    }

    if ($null -eq $executable) {
        Expand-LighthouseArchive -Path $archive.FullName -DestinationPath $extractRoot
        $executable = Get-ChildItem -LiteralPath $extractRoot -Filter $executableName -Recurse -File |
            Select-Object -First 1
    }

    if ($null -eq $executable) {
        throw "The Foundry executable '$executableName' was not found in '$extractRoot'."
    }

    $null = Confirm-LighthouseFoundryVersion -ExecutablePath $executable.FullName -Version $version
    return $executable.FullName
}

function Invoke-LighthouseFoundry {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [string] $ExecutablePath,

        [Parameter(Mandatory)]
        [string] $CastingPath,

        [Parameter(Mandatory)]
        [string] $PoursPath,

        [Parameter(Mandatory)]
        [ValidateSet('gauge', 'forge', 'cast')]
        [string] $Command,

        [AllowEmptyCollection()]
        [string[]] $AdditionalArguments = @()
    )

    $resolvedCastingPath = [System.IO.Path]::GetFullPath($CastingPath)
    $resolvedPoursPath = [System.IO.Path]::GetFullPath($PoursPath)
    $castingDirectory = Split-Path -Path $resolvedCastingPath -Parent

    $arguments = @(
        $Command
        '--file', $resolvedCastingPath
        '--pours', $resolvedPoursPath
        '--no-ledger'
        '--no-updater'
        '--format', 'text'
    ) + $AdditionalArguments

    $result = Invoke-LighthouseProcess -FilePath $ExecutablePath -ArgumentList $arguments -WorkingDirectory $castingDirectory
    if (-not [string]::IsNullOrWhiteSpace($result.StandardOutput)) {
        Write-Verbose $result.StandardOutput.TrimEnd()
    }
    if (-not [string]::IsNullOrWhiteSpace($result.StandardError)) {
        Write-Verbose $result.StandardError.TrimEnd()
    }

    return $result
}
