# Lighthouse

[![CI](https://github.com/melekbadreddine/lighthouse/actions/workflows/ci.yml/badge.svg)](https://github.com/melekbadreddine/lighthouse/actions/workflows/ci.yml)
[![PowerShell 7.6](https://img.shields.io/badge/PowerShell-7.6-5391FE?logo=powershell&logoColor=white)](https://github.com/PowerShell/PowerShell)
[![SigNoz v0.154.0](https://img.shields.io/badge/SigNoz-v0.154.0-orange)](https://signoz.io)
[![OpenTelemetry Collector v0.167.0](https://img.shields.io/badge/OTel%20Collector-0.167.0-4F5D95)](https://opentelemetry.io)

Lighthouse monitors Windows and Linux hosts with OpenTelemetry Collector Contrib and a
self-hosted SigNoz stack deployed through SigNoz Foundry. A PowerShell 7.6 module manages
the stack, agents, status checks, dashboards, and alerts.

> Status: Phase 2 of 6. The module foundation, pinned collector configuration, CI, and the
> pinned SigNoz stack deployment are in place. Agent, status, dashboard, and release commands
> land in the following phases.

## Architecture

```mermaid
flowchart LR
    subgraph Linux["Linux hosts"]
        L[Host] --> LC["OTel Collector Contrib<br/>systemd service"]
    end

    subgraph Windows["Windows hosts"]
        W[Host] --> WC["OTel Collector Contrib<br/>Windows service"]
    end

    LC -->|"OTLP 4317/4318"| ING["SigNoz ingester"]
    WC -->|"OTLP 4317/4318"| ING

    subgraph Docker["Docker host or WSL 2"]
        ING --> CH[("ClickHouse")]
        ING --> PG[("PostgreSQL")]
        UI["SigNoz UI :8080"] --> CH
        UI --> PG
        F["Foundry casting.yaml"] -.-> ING
        F -.-> CH
        F -.-> PG
    end

    MOD["Lighthouse PowerShell module"] -.->|"Foundry + Docker Compose"| Docker
    MOD -.->|"PowerShell remoting over SSH"| LC
    MOD -.->|"PowerShell remoting over SSH"| WC
```

ClickHouse and PostgreSQL are internal to the Compose network and are not published on the
host. The SigNoz UI binds to loopback by default; OTLP ingestion listens on `4317` and `4318`
for remote agents. See [Security](docs/security.md) before exposing either service beyond a
trusted network.

## Repository layout

```text
src/
  Lighthouse.psd1              # module manifest
  Lighthouse.psm1              # module loader
  Public/                      # exported commands
  Private/                     # internal helpers
  Templates/                   # collector YAML templates
  Assets/                      # dashboards and alerts as code (Phase 5)
deploy/signoz/                 # pinned Foundry casting and deployment guide
build/                         # pinned CI and validation scripts
tests/                         # Pester 5 tests
docs/                          # architecture, remote setup, security, screenshots
.github/workflows/             # ci.yml, e2e.yml, release.yml
```

## Pinned versions

| Component | Version |
|---|---|
| SigNoz | `v0.154.0` |
| SigNoz OTel Collector | `v0.144.20` |
| Foundry | `v0.5.0` |
| ClickHouse Server / Keeper | `25.12.5` |
| PostgreSQL | `16.16` |
| OpenTelemetry Collector Contrib | `0.167.0` |
| PowerShell | `7.6.11` |
| Pester | `5.7.1` |
| PSScriptAnalyzer | `1.24.0` |

Every download is version-pinned and verified against a SHA-256 checksum. No component uses
the `latest` tag.

## Quick start

Start the pinned SigNoz stack on a Linux Docker host or WSL 2:

```powershell
Import-Module ./src/Lighthouse.psd1
Start-LighthouseStack
Get-LighthouseStatus | Format-List
```

The UI is available at `http://127.0.0.1:8080`. Remote agents send OTLP to the host on
`4317` (gRPC) or `4318` (HTTP). Stop the stack without deleting telemetry:

```powershell
Stop-LighthouseStack
```

Use `Stop-LighthouseStack -RemoveVolumes -Confirm` to delete all telemetry volumes.

Deployment details, generated output, and manual Foundry commands are in
[deploy/signoz/README.md](deploy/signoz/README.md). Network hardening is covered in
[docs/security.md](docs/security.md).

Available commands:

- `Start-LighthouseStack` / `Stop-LighthouseStack`
- `Get-LighthouseStatus`

Planned commands:

- `Install-LighthouseAgent` / `Uninstall-LighthouseAgent`
- `Test-Lighthouse`
- `Publish-LighthouseAssets`

## Telemetry

Both agent configurations collect CPU, memory, disk, filesystem, network, load, paging, and
process metrics. Linux adds journald and selected log files; Windows adds the Application,
System, and Security event logs. Every record is tagged with `host.name`, `os.type`,
`deployment.environment`, and `environment`.

## Development

Install PowerShell 7.6.11, Pester 5.7.1, and PSScriptAnalyzer 1.24.0, then run:

```powershell
$files = Get-ChildItem -Path @('./src', './tests', './build') -Recurse -File -Include *.ps1, *.psm1, *.psd1
$violations = $files | Invoke-ScriptAnalyzer -Settings ./PSScriptAnalyzerSettings.psd1
if ($violations) { $violations | Format-Table -AutoSize }

Invoke-Pester -Path ./tests -CI -Output Detailed
```

Validate the rendered collector configuration for the current platform:

```powershell
./build/Test-CollectorConfigs.ps1
```

CI runs lint, tests, and collector configuration validation on both `ubuntu-latest` and
`windows-latest`.

## Security baseline

- Only ports `8080`, `4317`, and `4318` are published; ClickHouse, Keeper, and PostgreSQL
  stay on the internal Compose network.
- The SigNoz UI binds to `127.0.0.1` by default.
- Downloads are pinned and checksum-verified.
- Generated Foundry output is rejected if it contains a mutable image tag.
- No secrets or generated Foundry output are committed.
- System-changing commands support `-WhatIf` and `-Confirm`.
- `Invoke-Expression` is not used.

See [docs/security.md](docs/security.md) for firewall guidance, because Docker port
publishing bypasses UFW's `INPUT` rules on Linux.

## Screenshots

Screenshots of the SigNoz host overview dashboard, alert rules, and agent status are added
in Phase 6 after an end-to-end stack and agent run.
