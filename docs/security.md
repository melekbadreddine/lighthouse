# Security

Lighthouse is designed for a single Docker host or WSL 2 environment that is reachable only
on trusted networks. The defaults reduce exposure, but they do not replace host firewalls,
network segmentation, TLS, or authentication.

## Network exposure

The generated SigNoz stack publishes exactly three host ports:

| Port | Service | Default binding | Exposure guidance |
|---|---|---|---|
| `8080` | SigNoz UI/API | `127.0.0.1` | Keep on loopback and use an SSH tunnel, or allow only trusted administrator networks. |
| `4317` | OTLP gRPC | `0.0.0.0` | Allow only the agent host or subnet. OTLP is unauthenticated by default. |
| `4318` | OTLP HTTP | `0.0.0.0` | Allow only the agent host or subnet. OTLP is unauthenticated by default. |

ClickHouse Server (`9000`, `8123`), ClickHouse Keeper (`9181`), and PostgreSQL (`5432`) are
never published. Do not add host port mappings for them.

Verify the bindings on the Docker host:

```bash
docker compose --file deploy/signoz/pours/deployment/compose.yaml ps
ss -lntp | grep -E ':(8080|4317|4318|5432|8123|9000|9181)\b'
```

## Docker and host firewalls

Docker publishes container ports through its own NAT rules. On Linux, rules added to UFW or
the `INPUT` chain do not automatically block published container ports. Use one of these
controls instead:

- A cloud security group or network firewall in front of the host.
- The Docker `DOCKER-USER` iptables chain.
- An nftables ruleset that also covers Docker's forwarding path.

Example intent for `DOCKER-USER`: drop OTLP traffic from untrusted interfaces and allow only
the monitoring subnet. Apply this with your distribution's firewall tooling and test it
before relying on it.

```bash
sudo iptables -I DOCKER-USER -i eth0 -p tcp -m multiport --dports 4317,4318 -j DROP
sudo iptables -I DOCKER-USER -i eth0 -s 10.20.0.0/16 -p tcp -m multiport --dports 4317,4318 -j ACCEPT
```

These rules are examples, not a complete firewall. Persist them with your firewall manager.

## UI access

The UI is bound to loopback by default. Use an SSH tunnel:

```bash
ssh -L 8080:127.0.0.1:8080 user@signoz-host
```

Do not expose port `8080` directly to the public internet. Put TLS and authentication in
front of it if remote administrators need access.

## OTLP access

The OTLP receivers have no built-in authentication. Restrict `4317` and `4318` to the hosts
or network that run Lighthouse agents. If agents cross an untrusted network, terminate TLS
at a reverse proxy or use a private overlay network.

## Secrets

No credentials are committed to this repository. Foundry generates an internal PostgreSQL
password for the Compose network; it is not published. For production deployments, rotate
that credential, store it outside the repository, and protect the generated deployment
directory.

Never commit:

- `.env` files or API keys.
- SigNoz API keys used for dashboards and alerts.
- TLS private keys.
- Foundry output under `pours/`.
