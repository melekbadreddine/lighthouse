#Requires -Version 5.1

[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$version = '7.6.11'

switch ($env:PROCESSOR_ARCHITECTURE) {
    'AMD64' {
        $architecture = 'x64'
        $sha256 = '6be9b24d7675e053209e4c7a388f01524d95c8eb083523b45ee40523d91a463a'
    }
    'ARM64' {
        $architecture = 'arm64'
        $sha256 = 'ae726960c8259f5423cae95a2043c45550320077f4f24df5d75affc5f4d1e268'
    }
    default {
        throw "Unsupported processor architecture '$env:PROCESSOR_ARCHITECTURE'."
    }
}

$url = "https://github.com/PowerShell/PowerShell/releases/download/v$version/PowerShell-$version-win-$architecture.zip"
$temporaryRoot = if ($env:RUNNER_TEMP) { $env:RUNNER_TEMP } else { [System.IO.Path]::GetTempPath() }
$archivePath = Join-Path -Path $temporaryRoot -ChildPath "PowerShell-$version-$architecture.zip"
$toolCache = if ($env:RUNNER_TOOL_CACHE) { $env:RUNNER_TOOL_CACHE } else { Join-Path -Path $temporaryRoot -ChildPath 'lighthouse-tool-cache' }
$destination = Join-Path -Path (Join-Path -Path $toolCache -ChildPath 'pwsh') -ChildPath $version

Invoke-WebRequest -Uri $url -OutFile $archivePath -UseBasicParsing
$actualHash = (Get-FileHash -LiteralPath $archivePath -Algorithm SHA256).Hash
if ($actualHash -ne $sha256) {
    throw "Checksum mismatch for '$archivePath'. Expected '$sha256', got '$actualHash'."
}

if (Test-Path -LiteralPath $destination) {
    Remove-Item -LiteralPath $destination -Recurse -Force
}
New-Item -ItemType Directory -Path $destination -Force | Out-Null
Expand-Archive -LiteralPath $archivePath -DestinationPath $destination -Force

if ($env:GITHUB_PATH) {
    Add-Content -Path $env:GITHUB_PATH -Value $destination -Encoding ascii
}

& (Join-Path -Path $destination -ChildPath 'pwsh.exe') -NoLogo -NoProfile -Command '$PSVersionTable.PSVersion.ToString()'
