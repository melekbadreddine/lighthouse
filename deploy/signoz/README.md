# SigNoz stack deployment

Lighthouse deploys SigNoz with [SigNoz Foundry](https://github.com/SigNoz/foundry) in Docker
Compose mode. The casting in this directory pins every image and fixes the published ports.

## Components

| Component | Pinned image |
|---|---|
| SigNoz UI/API | `signoz/signoz:v0.154.0` |
| SigNoz OTel Collector ingester | `signoz/signoz-otel-collector:v0.144.20` |
| ClickHouse Server | `clickhouse/clickhouse-server:25.12.5` |
| ClickHouse Keeper | `clickhouse/clickhouse-keeper:25.12.5` |
| PostgreSQL | `postgres:16.16` |
| Foundry CLI | `v0.5.0` |

Foundry's built-in defaults use `latest` for SigNoz and the ingester. The casting overrides
those values, and `Start-LighthouseStack` rejects a generated Compose file that contains a
mutable image tag.

## Deploy with the module

```powershell
Import-Module ./src/Lighthouse.psd1
Start-LighthouseStack
```

The command:

1. Checks Docker and Docker Compose.
2. Downloads Foundry `v0.5.0`, verifies its SHA-256 checksum, and runs `gauge`.
3. Runs `forge` to generate `pours/deployment/compose.yaml`.
4. Verifies pinned images and that only ports `8080`, `4317`, and `4318` are published.
5. Runs `cast` to deploy the stack with Docker Compose.
6. Waits for `http://127.0.0.1:8080/api/v1/health`.

Generated output lives in `pours/` and is not committed.

## Deploy manually

```bash
foundryctl gauge --file casting.yaml
foundryctl forge --file casting.yaml
docker compose --file pours/deployment/compose.yaml up -d
```

Use the pinned Foundry release rather than the unpinned install script.

## Published ports

| Port | Purpose | Default binding |
|---|---|---|
| `8080` | SigNoz UI and API | `127.0.0.1` |
| `4317` | OTLP gRPC ingestion | `0.0.0.0` |
| `4318` | OTLP HTTP ingestion | `0.0.0.0` |

ClickHouse (`9000`, `8123`), ClickHouse Keeper (`9181`), and PostgreSQL (`5432`) are not
published on the host. They communicate only over the `signoz-network` Compose network.

Access the UI from another machine through an SSH tunnel:

```bash
ssh -L 8080:127.0.0.1:8080 user@signoz-host
```

Then open `http://127.0.0.1:8080` locally.

To expose the UI on a private interface, change the UI patch in `casting.yaml` to the
required host address, restrict port `8080` to trusted networks, and re-run
`Start-LighthouseStack`. See [security](../security.md) before exposing OTLP or the UI.

## Stop

```powershell
Stop-LighthouseStack
```

Volumes are retained. To permanently delete all telemetry:

```powershell
Stop-LighthouseStack -RemoveVolumes -Confirm
```

## Upgrades

Update the image references in `casting.yaml` and the matching version constants and tests,
then run `Start-LighthouseStack` again. Re-running creates any changed containers without
deleting existing volumes.
