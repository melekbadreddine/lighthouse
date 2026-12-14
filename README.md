# Lighthouse

[![CI](https://github.com/melekbadreddine/lighthouse/actions/workflows/ci.yml/badge.svg)](https://github.com/melekbadreddine/lighthouse/actions/workflows/ci.yml)
[![PowerShell 7.6](https://img.shields.io/badge/PowerShell-7.6-5391FE?logo=powershell&logoColor=white)](https://github.com/PowerShell/PowerShell)
[![SigNoz v0.154.0](https://img.shields.io/badge/SigNoz-v0.154.0-orange)](https://signoz.io)
[![OpenTelemetry Collector v0.167.0](https://img.shields.io/badge/OTel%20Collector-0.167.0-4F5D95)](https://opentelemetry.io)

Lighthouse monitors Windows and Linux hosts with OpenTelemetry Collector Contrib and a
self-hosted SigNoz stack deployed through SigNoz Foundry. A PowerShell 7.6 module manages
the stack, agents, status checks, dashboards, and alerts.

> Status: Phase 1 of 6. The module foundation, pinned versions, collector configuration
> rendering, and CI are in place. Stack, agent, dashboard, and release commands land in
> the following phases.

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
host. The SigNoz UI and OTLP ingestion ports are documented and configurable in the security
guide added in Phase 2.

## Repository layout

```text
src/
  Lighthouse.psd1              # module manifest
  Lighthouse.psm1              # module loader
  Public/                      # exported commands
  Private/                     # internal helpers
  Templates/                   # collector YAML templates
  Assets/                      # dashboards and alerts as code (Phase 5)
deploy/signoz/                 # Foundry casting and hardened examples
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

## Current usage

```powershell
Import-Module ./src/Lighthouse.psd1
Get-LighthouseStatus | Format-List
```

Planned commands:

- `Start-LighthouseStack` / `Stop-LighthouseStack`
- `Install-LighthouseAgent` / `Uninstall-LighthouseAgent`
- `Test-Lighthouse`
- `Get-LighthouseStatus`
- `Publish-LighthouseAssets`

## Telemetry

Both agent configurations collect CPU, memory, disk, filesystem, network, load, paging, and
process metrics. Linux adds journald and selected log files; Windows adds the Application,
System, and Security event logs. Every record is tagged with `host.name`, `os.type`,
`deployment.environment`, and `environment`.

## Development

Install PowerShell 7.6.11, Pester 5.7.1, and PSScriptAnalyzer 1.24.0, then run:

```powershell
$violations = Invoke-ScriptAnalyzer -Path ./src, ./tests -Recurse -Settings ./PSScriptAnalyzerSettings.psd1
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

- ClickHouse is never published on a host port.
- Downloads are pinned and checksum-verified.
- No secrets or generated Foundry output are committed.
- System-changing commands support `-WhatIf` and `-Confirm`.
- `Invoke-Expression` is not used.

## Screenshots

Screenshots of the SigNoz host overview dashboard, alert rules, and agent status are added
in Phase 6 after an end-to-end stack and agent run.
