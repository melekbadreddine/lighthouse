function Get-LighthouseCacheDirectory {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [string] $Path
    )

    if ([string]::IsNullOrWhiteSpace($Path)) {
        if (-not [string]::IsNullOrWhiteSpace($env:LIGHTHOUSE_CACHE)) {
            $Path = $env:LIGHTHOUSE_CACHE
        }
        else {
            $Path = Join-Path -Path (Get-Location).Path -ChildPath '.build/cache'
        }
    }

    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        New-Item -ItemType Directory -Path $Path -Force | Out-Null
    }

    return (Resolve-Path -LiteralPath $Path).Path
}

function Test-LighthouseChecksum {
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [string] $Path,

        [Parameter(Mandatory)]
        [ValidatePattern('^[a-fA-F0-9]{64}$')]
        [string] $ExpectedHash
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Cannot verify a checksum for missing file '$Path'."
    }

    $actualHash = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
    return [string]::Equals($actualHash, $ExpectedHash, [System.StringComparison]::OrdinalIgnoreCase)
}

function Confirm-LighthouseChecksum {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string] $Path,

        [Parameter(Mandatory)]
        [ValidatePattern('^[a-fA-F0-9]{64}$')]
        [string] $ExpectedHash
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Cannot verify a checksum for missing file '$Path'."
    }

    $actualHash = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
    if (-not [string]::Equals($actualHash, $ExpectedHash, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "Checksum mismatch for '$Path'. Expected '$ExpectedHash', got '$actualHash'."
    }

    return $actualHash
}

function Get-LighthouseChecksumFromFile {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string] $Path,

        [string] $FileName
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Checksum file '$Path' was not found."
    }

    foreach ($line in (Get-Content -LiteralPath $Path)) {
        if ($line -match '^\s*([a-fA-F0-9]{64})\s+\*?(.+?)\s*$') {
            $hash = $Matches[1]
            $candidateName = $Matches[2]
            if ([string]::IsNullOrWhiteSpace($FileName) -or
                $candidateName -eq $FileName -or
                [System.IO.Path]::GetFileName($candidateName) -eq $FileName) {
                return $hash.ToLowerInvariant()
            }
        }
        elseif ($line -match '^\s*([a-fA-F0-9]{64})\s*$' -and [string]::IsNullOrWhiteSpace($FileName)) {
            return $Matches[1].ToLowerInvariant()
        }
    }

    $target = if ([string]::IsNullOrWhiteSpace($FileName)) { 'any file' } else { $FileName }
    throw "No checksum for $target was found in '$Path'."
}

function Save-LighthouseDownload {
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Low')]
    [OutputType([System.IO.FileInfo])]
    param(
        [Parameter(Mandatory)]
        [System.Uri] $Uri,

        [Parameter(Mandatory)]
        [string] $DestinationPath,

        [switch] $Force
    )

    if ((Test-Path -LiteralPath $DestinationPath -PathType Leaf) -and -not $Force) {
        return Get-Item -LiteralPath $DestinationPath
    }

    $destinationDirectory = Split-Path -Path $DestinationPath -Parent
    if (-not (Test-Path -LiteralPath $destinationDirectory -PathType Container)) {
        New-Item -ItemType Directory -Path $destinationDirectory -Force | Out-Null
    }

    if (-not $PSCmdlet.ShouldProcess($DestinationPath, "Download $Uri")) {
        return
    }

    $temporaryPath = '{0}.{1}.download' -f $DestinationPath, [guid]::NewGuid().ToString('N')
    try {
        Invoke-WebRequest -Uri $Uri -OutFile $temporaryPath -UseBasicParsing -ErrorAction Stop
        Move-Item -LiteralPath $temporaryPath -Destination $DestinationPath -Force
    }
    finally {
        if (Test-Path -LiteralPath $temporaryPath -PathType Leaf) {
            Remove-Item -LiteralPath $temporaryPath -Force -ErrorAction SilentlyContinue
        }
    }

    return Get-Item -LiteralPath $DestinationPath
}

function Expand-LighthouseArchive {
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Low')]
    param(
        [Parameter(Mandatory)]
        [string] $Path,

        [Parameter(Mandatory)]
        [string] $DestinationPath
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Archive '$Path' was not found."
    }

    if (-not $PSCmdlet.ShouldProcess($DestinationPath, "Extract $Path")) {
        return
    }

    if (-not (Test-Path -LiteralPath $DestinationPath -PathType Container)) {
        New-Item -ItemType Directory -Path $DestinationPath -Force | Out-Null
    }

    if ($Path -like '*.zip') {
        Expand-Archive -LiteralPath $Path -DestinationPath $DestinationPath -Force -ErrorAction Stop
        return
    }

    if ($Path -like '*.tar.gz' -or $Path -like '*.tgz') {
        & tar -xzf $Path -C $DestinationPath
        if ($LASTEXITCODE -ne 0) {
            throw "Failed to extract '$Path' with tar (exit code $LASTEXITCODE)."
        }
        return
    }

    throw "Unsupported archive type for '$Path'. Expected .zip, .tar.gz, or .tgz."
}

function Get-LighthouseCollectorArchive {
    [CmdletBinding()]
    [OutputType([System.IO.FileInfo])]
    param(
        [string] $CachePath,

        [switch] $Force
    )

    $platform = Get-LighthousePlatform
    $asset = Get-LighthouseCollectorAsset -OS $platform.OS -Architecture $platform.Architecture
    $cacheDirectory = Get-LighthouseCacheDirectory -Path $CachePath
    $archivePath = Join-Path -Path $cacheDirectory -ChildPath $asset.FileName
    $version = $script:LighthouseVersions.CollectorContrib
    $downloadUri = [System.Uri]::new(
        "https://github.com/open-telemetry/opentelemetry-collector-releases/releases/download/v$version/$($asset.FileName)"
    )

    $archive = Save-LighthouseDownload -Uri $downloadUri -DestinationPath $archivePath -Force:$Force
    if ($null -eq $archive) {
        return
    }

    Confirm-LighthouseChecksum -Path $archive.FullName -ExpectedHash $asset.Sha256 | Out-Null
    return $archive
}

function Get-LighthouseFoundryArchive {
    [CmdletBinding()]
    [OutputType([System.IO.FileInfo])]
    param(
        [string] $CachePath,

        [switch] $Force
    )

    $platform = Get-LighthousePlatform
    $asset = Get-LighthouseFoundryAsset -OS $platform.OS -Architecture $platform.Architecture
    $cacheDirectory = Get-LighthouseCacheDirectory -Path $CachePath
    $archivePath = Join-Path -Path $cacheDirectory -ChildPath $asset.FileName
    $version = $script:LighthouseVersions.Foundry
    $downloadUri = [System.Uri]::new(
        "https://github.com/SigNoz/foundry/releases/download/$version/$($asset.FileName)"
    )

    $archive = Save-LighthouseDownload -Uri $downloadUri -DestinationPath $archivePath -Force:$Force
    if ($null -eq $archive) {
        return
    }

    Confirm-LighthouseChecksum -Path $archive.FullName -ExpectedHash $asset.Sha256 | Out-Null
    return $archive
}
