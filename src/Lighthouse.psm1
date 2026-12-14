#Requires -Version 7.6

Set-StrictMode -Version Latest

$script:LighthouseModuleRoot = $PSScriptRoot
$script:LighthouseRepositoryRoot = Split-Path -Path $PSScriptRoot -Parent

foreach ($folderName in @('Private', 'Public')) {
    $folderPath = Join-Path -Path $PSScriptRoot -ChildPath $folderName
    if (-not (Test-Path -LiteralPath $folderPath -PathType Container)) {
        continue
    }

    Get-ChildItem -LiteralPath $folderPath -Filter '*.ps1' -File |
        Sort-Object -Property Name |
        ForEach-Object {
            . $_.FullName
        }
}
