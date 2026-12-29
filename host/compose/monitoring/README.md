---
title: "Intel Server Monitoring Stack (Prometheus, Grafana, cAdvisor)"
date: 2026-12-29
tags:
  - homelab/monitoring
  - docker-compose
  - grafana
  - prometheus
status: evergreen
aliases:
  - "intel-server Monitoring"
---

# Intel Server Monitoring Stack

Single-node observability stack for `intel-server` (`10.0.1.96`), managed via Docker Compose (`prometheus`, `node-exporter`, `cadvisor`, `grafana`).

## Architecture

```mermaid
graph LR
    NE["node-exporter :9100"] --> PROM["Prometheus :9090"]
    CAD["cadvisor :8080<br/>(stack labels whitelisted)"] --> PROM
    CADDY["caddy :9180/metrics<br/>(internal monitoring net)"] --> PROM
    IMMICH["immich-server :8081/:8082<br/>(internal monitoring net)"] --> PROM
    PROM --> GRAF["Grafana :3000<br/>(grafana.bar2sek.com)"]
```

- **Internal `monitoring` Docker network:** External bridge network (`docker network create monitoring`) shared by `prometheus`, `caddy`, and `immich-server`. App metrics endpoints (`caddy:9180`, `immich-server:8081`/`8082`) are never published to host LAN ports.
- **Low-cardinality stack grouping:** `cadvisor` keeps `--store_container_labels=false` and enables only `--whitelisted_container_labels=com.docker.compose.project,com.docker.compose.service`, allowing Grafana to group containers dynamically by Compose stack without label bloat.

## Provisioned Dashboards

All dashboards under `dashboards/` are auto-provisioned into Grafana's **Homelab** folder (refreshed every 30s):

| Dashboard | UID | Purpose |
| :--- | :--- | :--- |
| **Intel Server & Containers Overview** | `intel-server-overview` | Host CPU/RAM/ZFS/NVMe stats, per-stack grouped container boxes (Memory & CPU) with click-through drill-down links, sortable container resource table, and host/container trends. |
| **Container Detail** | `container-detail` | Templated `$stack` / `$container` deep-dive: status, uptime, CPU breakdown & throttling, memory (working set/RSS/cache/swap), processes/FDs, network RX/TX & drops, and filesystem I/O. |
| **Caddy HTTP Ingress** | `caddy-ingress` | Per-host request rate, 4xx/5xx error rates, in-flight requests, p50/p95/p99 latency, response throughput, config reload status, and Caddy container resources. |
| **Immich Photos** | `immich-app` | All 4 Immich containers' CPU/RAM/disk/network, Caddy HTTP traffic & latency for `photos.bar2sek.com` / `immich.bar2sek.com`, and native OpenTelemetry API + worker job queue metrics. |
| **Home Assistant** | `home-assistant-app` | `home-assistant` + `ha-mcp` resources, entity counts & unavailable-sensor table, state changes/min by domain, Caddy HTTP traffic/latency, top power sensors, and thermostat current vs. target temps. |
| **ntfy Notifications** | `ntfy-app` | Messages published/cached, active subscribers/topics/visitors, HTTP request rates (ntfy + Caddy), and container CPU/memory. |
| **Storage — ZFS & SMART Drive Health** | `storage-zfs-smart` | ZFS `tank` pool state/capacity/ARC hit ratio, SMART pass/fail status, temps, power-on hours, NVMe wear, and per-drive throughput/IOPS across all 8 SSDs. |

## First-Time Network Setup & Deployment

Create the shared internal `monitoring` network once on `intel-server`, then recreate the three stacks that attach to it (`monitoring`, `core`, `media-photos`):

```bash
docker network create monitoring
```

Then from each stack directory on `intel-server`:

```bash
docker compose -f /var/mnt/tank/apps/monitoring-stack/compose.yaml up -d
docker compose -f /var/mnt/tank/apps/core-stack/compose.yaml up -d
docker compose -f /var/mnt/tank/apps/immich-stack/compose.yaml up -d
```

## Verification

1. **Prometheus targets:** On `intel-server`, check `curl -s http://127.0.0.1:9090/api/v1/targets | jq '.data.activeTargets[] | {job: .labels.job, health: .health}'` — `prometheus`, `node-exporter`, `cadvisor`, `caddy`, `immich-api`, and `immich-microservices` should all report `up`.
2. **Grafana dashboards:** Open `https://grafana.bar2sek.com`, go to **Dashboards -> Homelab**, and verify all 4 dashboards appear. Clicking any container tile or table row on **Intel Server & Containers Overview** should jump into **Container Detail** pre-filtered to that container.
