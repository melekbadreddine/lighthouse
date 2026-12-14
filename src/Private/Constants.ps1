$script:LighthouseVersions = [ordered]@{
    Module           = '0.1.0'
    SigNoz           = 'v0.154.0'
    SigNozCollector  = 'v0.144.20'
    Foundry          = 'v0.5.0'
    ClickHouse       = '25.12.5'
    Postgres         = '16.16'
    CollectorContrib = '0.167.0'
    PowerShell       = '7.6.11'
}

$script:LighthouseImageReferences = [ordered]@{
    Signoz          = 'signoz/signoz:v0.154.0'
    Ingester        = 'signoz/signoz-otel-collector:v0.144.20'
    TelemetryStore  = 'clickhouse/clickhouse-server:25.12.5'
    TelemetryKeeper = 'clickhouse/clickhouse-keeper:25.12.5'
    MetaStore       = 'postgres:16.16'
}

$script:LighthouseCollectorAssets = @{
    'linux-amd64'   = [pscustomobject]@{
        FileName     = 'otelcol-contrib_0.167.0_linux_amd64.tar.gz'
        Sha256       = 'd18d46290e760f6bdd3bed1a5d867e3431609532f429976d70082f37418872b8'
        ArchiveType  = 'tar.gz'
        Executable   = 'otelcol-contrib'
    }
    'linux-arm64'   = [pscustomobject]@{
        FileName     = 'otelcol-contrib_0.167.0_linux_arm64.tar.gz'
        Sha256       = '2d5c09d39b8bfb3d5d86c6d5646388ffbd59c08262129e1efa0e24a969ee14ad'
        ArchiveType  = 'tar.gz'
        Executable   = 'otelcol-contrib'
    }
    'windows-amd64' = [pscustomobject]@{
        FileName     = 'otelcol-contrib_0.167.0_windows_amd64.tar.gz'
        Sha256       = 'ef35fd842f49c3627c3b252a4ff59842114753160fd97fdac877b3dc218dd51a'
        ArchiveType  = 'tar.gz'
        Executable   = 'otelcol-contrib.exe'
    }
    'windows-arm64' = [pscustomobject]@{
        FileName     = 'otelcol-contrib_0.167.0_windows_arm64.tar.gz'
        Sha256       = 'ceeeb186648fbb4b5424da6fcf598cd17294791d602be486cfed410bd7b6b6c0'
        ArchiveType  = 'tar.gz'
        Executable   = 'otelcol-contrib.exe'
    }
}

$script:LighthouseFoundryAssets = @{
    'linux-amd64'   = [pscustomobject]@{
        FileName    = 'foundry_linux_amd64.tar.gz'
        Sha256      = 'b2f21e0cf12e9fa0f32dcaf414ec97823b32a29c3252bee23b896d158af2c650'
        ArchiveType = 'tar.gz'
    }
    'linux-arm64'   = [pscustomobject]@{
        FileName    = 'foundry_linux_arm64.tar.gz'
        Sha256      = '0482f952b706c46d4030df825bf6abde7cadacde4a35d121ab93098025e7a194'
        ArchiveType = 'tar.gz'
    }
    'windows-amd64' = [pscustomobject]@{
        FileName    = 'foundry_windows_amd64.tar.gz'
        Sha256      = '96fb8dc23e99a42949c0f8f5e286478d977069a20eeb593b9824b2a8f4c7ad47'
        ArchiveType = 'tar.gz'
    }
    'windows-arm64' = [pscustomobject]@{
        FileName    = 'foundry_windows_arm64.tar.gz'
        Sha256      = '98fa831fe4f14304cb820e4fafe79726c98309ca02b457d8c67b9cea1e067eb5'
        ArchiveType = 'tar.gz'
    }
}

$script:LighthousePowerShellAssets = @{
    'linux-x64'   = [pscustomobject]@{
        FileName = 'powershell-7.6.11-linux-x64.tar.gz'
        Sha256   = '8c0150127a24e1d2058b725d205fde9c64217934f9ff7bb1b5e14ccc68a2d798'
    }
    'linux-arm64' = [pscustomobject]@{
        FileName = 'powershell-7.6.11-linux-arm64.tar.gz'
        Sha256   = '92e565d57588b625d3f086b94101bc5b1250cc22d07f50b02b1f7313fee7ebb0'
    }
    'win-x64'     = [pscustomobject]@{
        FileName = 'PowerShell-7.6.11-win-x64.zip'
        Sha256   = '6be9b24d7675e053209e4c7a388f01524d95c8eb083523b45ee40523d91a463a'
    }
    'win-arm64'   = [pscustomobject]@{
        FileName = 'PowerShell-7.6.11-win-arm64.zip'
        Sha256   = 'ae726960c8259f5423cae95a2043c45550320077f4f24df5d75affc5f4d1e268'
    }
}
