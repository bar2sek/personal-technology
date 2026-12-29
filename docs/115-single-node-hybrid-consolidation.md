---
title: "Single-Node Consolidation: uCore (bootc) + Docker Compose + AWS Hybrid"
date: 2026-12-09
tags:
  - homelab/architecture
  - homelab/power
  - linux/bootc
  - linux/ucore
  - docker
  - storage/zfs
  - aws/hybrid
  - aws/ssm
  - aws/iam-roles-anywhere
status: in-progress
aliases:
  - "Single-Node Consolidation"
  - "pc-node-04 Migration"
  - "uCore bootc Docker AWS Hybrid"
---

# ⚡ Single-Node Consolidation: Universal Blue `uCore` (`bootc`) + Butane/Ignition + Docker Compose + AWS Hybrid

> [!IMPORTANT]
> **Status (`in-progress`, decided 2026-12-09, cutover sequence updated 2026-12-10):** The remaining Talos nodes (`sm-node-02`, `sm-node-03`, `pc-node-05`) stay live while `pc-node-04` is rebuilt in parallel so **Home Assistant keeps collecting Refoss + Lennox S40 energy telemetry continuously** (~2–5 minute cutover gap). Legacy cluster decommission happens only after `pc-node-04` cutover and backups are verified complete, at **$0 new hardware spend**.

---

## 1. Overview & Measured Baseline (2026-12-09)

While the multi-node Talos + Rook-Ceph cluster provides a true local cloud, live telemetry shows massive idle hardware overhead for actual household workloads (~$39/month continuous power draw for under 3 cores of work). Consolidating 24/7 services onto a single all-flash Linux host (`pc-node-04`) cuts ~240–255 W of continuous load, reduces the electric bill by ~$21–$23/month (~$250–$275/year), shrinks the continuous house base load for future solar and battery sizing (tracked in the home-projects solar-battery planning docs), and aligns daily operations directly with enterprise Linux and AWS hybrid patterns.

### Measured Power Draw (24-Hour Telemetry, 2026-12-09)

| Load Group | Source | 24h Average Draw | Est. Monthly Cost ($0.12/kWh) | Notes |
| :--- | :--- | :---: | :---: | :--- |
| **Furnace Room Breaker (Circuit 9)** | Refoss EM16P | **447 W** *(433–473 W)* | **~$39.00/mo** *(~$470/yr)* | ~326 kWh/month total on circuit |
| `ups-01` (`ups-rack`) | NUT `ups_load` | 22.4% (~200 W of 900 W) | ~$17.50/mo | UniFi core, `omni-server`, `sm-node-02`, `sm-node-03` (`sm-node-01` already off) |
| `ups-02` (`ups-storage`) | NUT `ups_load` | 15.1% (~136 W of 900 W) | ~$11.90/mo | `pc-node-04` (with 4 HDDs), `pc-node-05` (idle w/ RTX 4070 + 2 HDDs), rack fans |
| Circuit / UPS Overhead | Remainder | ~110 W | ~$9.60/mo | Dual-UPS conversion/float losses + shared Furnace Room circuit loads |
| **Target Post-Consolidation** | Projected | **~190–205 W** | **~$16–$18/mo** | Cuts ~240–255 W (~$21–$23/mo saved at **$0 hardware cost**) |

### Measured Live Workload Utilization (All 4 Active Nodes)

| Metric | Live Measured Total | Breakdown / Notes |
| :--- | :---: | :--- |
| **CPU** | **~2.75 cores** | `sm-node-03`: 1.38 · `sm-node-02`: 0.76 · `pc-node-04`: 0.45 · `pc-node-05`: 0.15 (gaming VM off) |
| **Memory** | **~35.4 GiB** | Majority is Kubernetes + Rook-Ceph overhead; user apps require ~6–8 GiB |
| **Storage (Ceph Logical)** | **~76.5 GiB** | ~235 GiB raw across 3× replication (plus unused capacity across 20 OSDs) |

---

## 2. Architecture Decisions & Trade-Offs

### Hardware: Reuse `pc-node-04` As-Is ($0 Spend)

- **Chosen (`pc-node-04`):** Existing rackmount chassis with AMD Ryzen 7 3800X (8C/16T), 64 GB DDR4 RAM, Dual 10G SFP+ (Intel X520), and ample internal 2.5"/3.5" drive bays. Removing its 4 old spinning HDDs (~20–25 W) leaves an all-flash host idling around **~45–60 W**.
- **Why not buy new hardware?** A new low-power Intel mini-ITX build (~$700–$1,000) or 10G Mac Mini + Thunderbolt DAS (~$1,100–$1,500) idles around ~12–25 W. Saving that extra ~25–35 W only saves ~$2.50/month (~$30/year) — a **20–30 year payback** that cannot be justified, especially with elevated DDR5/LPDDR5X memory pricing. AMD Strix Halo boards (Framework Desktop Mainboard / Minisforum BD395i MAX) also charge a steep premium for local-AI iGPU/soldered memory while omitting native SATA bays.
- **Preserved in-chassis upgrade paths (only if needed later):**
  - **CPU/APU swap:** A used monolithic AM4 APU (e.g., Ryzen 5 5600G or 5700G, ~$90–$120) drops directly into the existing board later to shave ~15 W off Zen 2 chiplet idle and add an iGPU.
  - **Frigate accelerator:** A low-profile Intel Arc A310 (~$100, see [[507-frigate-nvr-cameras|docs/507]]) fits a free PCIe slot if camera count outgrows CPU OpenVINO detection/decoding.
  - **Bulk storage:** Open 3.5" bays remain ready for 1–2 existing 4TB IronWolf HDDs only if Frigate grows into multi-camera 24/7 continuous recording.

### Disposition of Existing Fleet

| Asset | Disposition | Power Saved |
| :--- | :--- | :--- |
| `sm-node-01`, `sm-node-02`, `sm-node-03` | Powered off and shelved intact (not sold; kept as cold reserve) | ~100–120 W |
| `omni-server` (Dell OptiPlex Micro) | Powered off and shelved (Omni/Dex no longer needed; NUT moves to `pc-node-04`) | ~10–15 W |
| `ups-storage` (`ups-02`) | Powered off; single `ups-rack` (`ups-01`) easily covers `pc-node-04` + UniFi core | ~15–20 W |
| 2nd `USW-Aggregation` switch | Powered off and kept as spare (single `USW-Aggregation` handles UDM-Pro + `pc-node-04` 10G) | ~10–15 W |
| `pc-node-04` old HDDs (3TB, 2TB, 2× 1TB) | Unplugged and shelved intact | ~20–25 W |
| `pc-node-05` (Ryzen 7600 + RTX 4070) | Leaves the 24/7 cluster permanently; reclaimed as an on-demand bare-metal desktop gaming PC | ~60–75 W |

### Host OS & Container Runtime: Universal Blue `uCore` (`bootc`) + Butane/Ignition + Docker Compose

- **Decision (2026-12-21 — Switched from Ubuntu Server LTS + `cloud-init` + Ansible):** Adopt **Universal Blue `uCore` (`bootc`)** with a small custom `Containerfile` built weekly in **GitHub Actions** (pushing a signed OCI OS image to GHCR/ECR) and one-time **Butane/Ignition** bare-metal provisioning across both the 24/7 Intel server and the garage Ryzen 3800X NAS.
- **Why `uCore` (`bootc`) wins over Ubuntu + Ansible here:**
  - **100% declarative & immutable rootfs:** Eliminates mutable `apt` drift, half-applied upgrades, and configuration-management snowflakes. Instant `bootc rollback` to the prior boot slot if an update ever misbehaves.
  - **CI-matched, signed OpenZFS + kernel:** Upstream `uCore` compiles and signs OpenZFS against the exact kernel in CI—no risk of a kernel update breaking ZFS DKMS modules on reboot.
  - **Cleaner patching for the RTC-wake NAS:** `bootc-fetch-apply-updates` stages new OS layers quietly into the inactive boot slot during the nightly ~2-hour backup window, and the next nightly RTC wake boots cleanly into the new OS (zero risk of `poweroff` interrupting an in-flight `apt` upgrade).
  - **Golden Image CI/CD replaces AWS SSM Patch Manager:** Weekly GitHub Actions rebuilds (`Containerfile` → Trivy CVE scan → signed GHCR image → `bootc` atomic rollout) mirror **RHEL Image Mode** and **AWS Bottlerocket** while keeping AWS **SSM Session Manager**, **State Manager**, and **IAM Roles Anywhere** intact.
  - **Zero VM overhead on Linux:** Like Ubuntu, Docker/Podman containers run natively on the Linux kernel (unlike macOS Docker Desktop, which is why `nix-darwin` + `home-manager` stays on the Mac). `uCore` includes Docker Engine out of the box, keeping Compose files portable.
- **Trade-offs accepted upfront:**
  - **One-time Butane/Ignition provisioning** instead of Ubuntu's TUI installer (including mirrored NVMe root via `mdadm` on the Intel box).
  - **SELinux enforcing:** Compose bind mounts require `:Z`/`:z` labels and hardware passthrough (USB UPS for NUT, `/dev/dri` for Intel iGPU) may need a one-time SELinux policy check.
  - **Weekly CI pipeline ownership:** Small GitHub Actions workflow builds the custom image (`uCore` base + `amazon-ssm-agent`, `nut`, `sanoid`/`syncoid`, `lazydocker`); upstream package changes fail loudly in CI *before* touching live servers.
- **Alternatives evaluated and set aside:**
  - **Ubuntu Server LTS + `cloud-init` + Ansible + SSM Patch Manager:** Classic enterprise standard and lowest day-1 friction, but keeps a mutable `apt` rootfs and requires ongoing Ansible host-state maintenance when Ansible itself is not the primary learning goal.
  - **Talos + Rook-Ceph:** Unnecessary complexity and resource overhead on a single node when Kubernetes is not part of day-to-day career work.
  - **Proxmox VE:** Useful for multi-OS VMs and UI snapshots, but adds an extra hypervisor layer and lacks clean end-to-end declarativeness when every workload is a container.
  - **Home Assistant OS (HAOS):** Adds the Supervisor/Add-on store, where every add-on is just a Docker container underneath. Keeping Home Assistant containerized in Compose keeps companion services (MQTT, Zigbee2MQTT, `ha-mcp`) declarative in Git.
  - **NixOS:** Shares ~85% of the `nix-darwin` mental model, but sees almost no enterprise adoption compared to `bootc` / RHEL Image Mode.

### Identity & SSO: Direct Microsoft Entra ID (Retire Authentik)

- **Decision (2026-12-09):** Authentik is **not migrated** to `pc-node-04`. Microsoft Entra ID becomes the single direct IdP across AWS IAM Identity Center (SAML 2.0 + SCIM, [[420-aws-mini-enterprise-architecture|docs/420]]), Azure, Cloudflare Access, and self-hosted apps with native OIDC (Grafana and Immich).
- **Benefits:** Removes 3 stateful containers (Authentik server, worker, and Postgres) from the `pc-node-04` Compose stack and eliminates `auth.bar2sek.com` as a local runtime dependency.
- **Cutover boundary:** Leave Authentik and its Entra app registration (`bootstrap/azure/entra.tf`) untouched on the live Talos cluster until `pc-node-04` Grafana and Immich direct Entra OIDC logins are verified, then retire the Authentik Entra app registration and `auth.bar2sek.com` DNS/tunnel routes.

### Remote Access: UDM-Pro Native WireGuard (Retire Cloudflare Tunnel & Tailscale)

- **Decision (2026-12-16):** Retire `cloudflared`, all public Cloudflare Tunnel / Access routes, and Tailscale on the single-node server once cutover is complete. Remote access moves to the **UDM-Pro's built-in WireGuard VPN server** (1 cryptographically silent UDP port, zero third-party SaaS dependency, survives Ubuntu host reboots, native LAN DNS).
- **Preserved `*.bar2sek.com` UX:** Cloudflare remains the authoritative DNS provider for **Dynamic DNS** (random/obfuscated DDNS hostname updated by the UDM-Pro), **Let's Encrypt DNS-01 wildcard certificates** (`*.bar2sek.com` via Caddy), and **Email Routing** (`@bar2sek.com`), with zero public HTTP ingress. Split-horizon UDM-Pro DNS + Apple WireGuard **On-Demand** (auto-connect off home Wi-Fi, auto-disconnect at home) gives seamless `*.bar2sek.com` HTTPS everywhere with zero app-level Access cookie friction.
- **Fallback:** UniFi Teleport (built into UDM-Pro) remains available for rare UDP-blocking Wi-Fi networks, and Tailscale can be re-added via Ansible in minutes if GFiber ever introduces CGNAT.
- **Cutover boundary:** Leave existing Kubernetes `cloudflared` and Tailscale pods untouched during the parallel build; retire the Cloudflare Tunnel, Access apps, and public tunnel CNAMEs in `infra-cloud-deployments/terraform/cloudflare` during Phase 5 decommission.

### Cloud Control Plane & Container Visibility: AWS SSM State Manager + Grafana + `lazydocker`

- **Decision (2026-12-18):** Keep web dashboard sprawl to a minimum — do **not** deploy Portainer, Dockge, Dozzle, or Homepage (and avoid exposing the Docker socket to any web UI at all). Instead, split control-plane and visibility cleanly across tools already in the architecture:
  - **GitHub + AWS SSM (Cloud Control Plane):** GitHub Actions builds and signs the `uCore` (`bootc`) OS image weekly (replacing OS patch management), while GitHub Actions OIDC → `ssm:SendCommand` pushes Compose PR merges immediately and a scheduled **AWS SSM State Manager Association** periodically converges the Compose stack back to `main` (`git pull` + `docker compose up -d --remove-orphans`) for drift self-healing and compliance reporting in the AWS Console.
  - **Grafana + Prometheus + cAdvisor (Single Local Dashboard):** Main web dashboard for container up/down status, per-container CPU/RAM, host health, UPS telemetry, and energy trends.
  - **`lazydocker` over AWS SSM Session Manager (Live TUI & Logs):** Audited, zero-inbound-port terminal view for real-time container inspection and log tailing whenever deep troubleshooting is needed.
- **Why this wins:** Zero ClickOps drift, zero extra dashboard URLs to maintain, zero Docker socket proxy surface area, and full offline resilience (`pc-node-04` runs 100% locally if WAN/AWS is unavailable).

---

## 3. Target Architecture

```mermaid
graph TD
    subgraph LAN["Home Network & Power (Single UPS + Single 10G Switch)"]
        UDMP["UDM-Pro Gateway (Router / DHCP / Split DNS / WireGuard VPN)"]
        AGG["Single USW-Aggregation (10G SFP+ Core)"]
        SW1G["USW-24-G2 (1G LAN / IoT / Cameras)"]
        UPS1["Primary Rack UPS (ups-rack · 1500VA/900W)"]
        GARAGE["Garage Synology DS713+ (Tier 3 Local Backups + Time Machine)"]
    end

    subgraph HOST["24/7 Intel Server (uCore bootc · 32GB DDR4 · All-Flash)"]
        OS["Immutable Host (Butane/Ignition + GH Actions bootc Image + SSM Agent + NUT)"]
        ZFS["ZFS Pool: tank (4x 2TB Crucial MX500 All-Flash + sanoid snapshots)"]
        DOCKER["Docker Compose Stack (HA, Immich, Actual, Grafana/Prom, ntfy, Frigate, CUPS, TeslaMate)"]
        NET["Caddy Reverse Proxy (CF DNS-01 *.bar2sek.com · Zero Public Ingress)"]
        OS --- ZFS
        OS --- DOCKER
        OS --- NET
    end

    subgraph AWS_PROD["AWS: acct-aws-homelab-prod (< $10/mo Baseline)"]
        SSM["AWS SSM Hybrid Activation (Session Mgr · State Mgr · Inventory · Parameter Store)"]
        RA["IAM Roles Anywhere (Local CA Trust Anchor -> Short-Lived STS)"]
        S3["Object-Locked S3 Backups + Immich Deep Archive"]
        GHA["GitHub Actions OIDC -> ssm:SendCommand (Zero Inbound Ports)"]
        WATCH["EventBridge + Lambda + SNS (Off-Prem Watchdog)"]
    end

    subgraph AWS_SBX["AWS: acct-aws-sandbox-lab (On-Demand · $0 Idle)"]
        LAB["Disposable Terraform Labs (Site-to-Site VPN · TGW · Route 53 Resolver)"]
    end

    UPS1 -->|"AC Power + USB Telemetry"| HOST
    UDMP --- AGG
    AGG -->|"10G SFP+ DAC"| HOST
    AGG --- SW1G
    SW1G --- GARAGE
    HOST -->|"Nightly restic / pg_dump"| GARAGE
    HOST <-->|"No Inbound Ports"| SSM
    HOST -->|"X.509 Auth -> Temp STS"| RA
    RA --> S3
    GHA -->|"CI/CD Deploy"| SSM
    HOST -.->|"Heartbeat"| WATCH
    UDMP -.->|"Disposable Lab Sessions Only"| LAB
```

---

## 4. Hardware, Storage (All-Flash ZFS) & Rack Cabling Plan

### Drive Allocation (Updated 2026-12-19 — Three-Machine Flash & HDD Map)

| Machine / Role | Hardware | Details & Notes |
| :--- | :--- | :--- |
| **24/7 Intel Server (`ASUS PRIME B760M-A AX D4`) — OS & Docker** | **1TB Crucial P3 Plus NVMe** + **1TB Crucial P3 NVMe** *(mirrored)* | Universal Blue `uCore` (`bootc`) root (`/`), `/var/lib/docker`, logs across both onboard PCIe 4.0 M.2 slots (`mdadm` RAID1 via Butane/Ignition). Wipe old Ceph labels on the P3 (`wipefs -a`). |
| **24/7 Intel Server — All-Flash Data Pool (`tank`)** | **4× or 6× 2TB Crucial MX500 SATA SSDs** *(native SATA only)* | Start cutover with 4 free MX500s (3 from `pc-node-04` + 1 from parked `sm-node-01`, SMART-checked; avoid suspect `sm-node-01` SATA cables per [[114-sm-node-01-sata-fault-osd6\|docs/114]]). If the B760M board has **6 native SATA ports**, expand to **6× MX500 (RAIDZ2, ~7.3 TiB)** after `just lab-down`; if **4 native SATA ports**, stay at **4× MX500 (RAIDZ1, ~5.5 TiB)** and **do not add a PCIe SATA card** (preserves Intel deep C-states; keep the other 2× MX500 as instant cold spares). |
| **Garage Ryzen 3800X NAS** | **1TB Sabrent Rocket NVMe** (OS) + **4× 4TB IronWolf** (RAIDZ1) + **2× 2TB MX500** (`special` vdev mirror) | Pull-only nightly RTC-wake backup vault (~10.9 TiB). The mirrored MX500 `special` vdev accelerates ZFS metadata, `syncoid`/`restic` scans, and monthly scrubs so the box finishes and powers off sooner. *(Verify AM4 M.2 slot does not disable SATA 5/6.)* |
| **Gaming PC (`pc-node-05`)** | **2× 2TB Sabrent NVMe** *(from `sm-node-01` + `sm-node-02`)* | **4TB** all-Sabrent TLC NVMe for bare-metal **Bazzite (`bootc`, NVIDIA)** OS + game library (unified Universal Blue fleet with the two `uCore` servers; zero SATA bays in mITX case). |
| **Cold Spares (Shelved)** | 2× 180GB Intel 335, 240GB Kingston SQ500S3, 80GB Intel 320, 250GB MX500, 4× old HDDs *(+ 2× 2TB MX500 if B760M has 4 SATA)* | Kept offline as zero-wait replacements and cold Talos rollback media. |

> [!WARNING] Ceph BlueStore Label Hygiene Before `zpool create`
> Per [[110-ephemeral-var-migration|docs/110]], Ceph Squid writes backup BlueStore labels at 1, 10, 100, and 1000 GiB offsets. Run `wipefs -a` (and `blkdiscard` on SSDs / zero offsets if needed) on each MX500 before creating the ZFS pool so stale Ceph signatures cannot interfere with partitioning or device discovery.

### ZFS Pool Topology Options (4× 2TB MX500)

| Topology | Usable Capacity | Fault Tolerance | Trade-Off |
| :--- | :---: | :--- | :--- |
| **RAIDZ1 (4-wide)** *(Recommended)* | **~5.5 TB** | Any 1 drive | Maximum all-flash capacity for Immich + Frigate + apps; plenty of IOPS on SSDs. |
| **Striped 2-Way Mirrors (2×2)** | **~3.6 TB** | 1 drive per vdev | Highest random write IOPS and fastest rebuilds; easy 2-drive expansion later. |

### ZFS Dataset Layout & Sizing Justification

- **Datasets under `tank`:** `compression=lz4`, `atime=off`, automated hourly/daily/monthly local snapshots via `sanoid`:
  - `tank/apps/home-assistant`
  - `tank/apps/immich` *(library + postgres + thumbnails)*
  - `tank/apps/actual-budget`
  - `tank/apps/monitoring` *(Prometheus TSDB + Grafana + Alertmanager)*
  - `tank/apps/ntfy`
  - `tank/apps/frigate` *(clips/recordings; `recordsize=1M`)*
  - `tank/apps/cups`
  - `tank/apps/teslamate`
  - `tank/backups` *(local staging before Synology/S3 sync)*
- **Why all-flash is more than enough today:**
  - **Immich:** Real photo library is ~25 GB ([[504-immich-photo-backup|docs/504]]) — negligible on a 3.6–5.5 TB flash pool.
  - **Frigate:** ~130 GB for 1 camera or ~775 GB for 6 cameras at 3d continuous / 7d motion / 30d alerts ([[507-frigate-nvr-cameras|docs/507]]). Using motion/object-only recording cuts SSD writes by ~90%, and spread across 4× MX500s (700 TBW rated each = 2,800 TBW combined), flash endurance is not a near-term bottleneck. Add a single 4TB IronWolf (~5–6 W) only if 6+ cameras ever run 24/7 continuous recording with multi-week retention.

### Bulk HDD Strategy & S3 Crossover Analysis (4× 4TB IronWolf `ST4000VN008`)

> [!NOTE] Decision (2026-12-15): Build Option C Now — Repurposed Ryzen 3800X Garage Pull-Backup Box (~$80 Total Outlay)
> Instead of buying a $500–$600 4-bay commercial NAS (17+ year power payback), deploy the four `ST4000VN008` IronWolf drives now in the repurposed Ryzen 7 3800X as a **scheduled (RTC-wake), pull-based, ransomware-isolated garage backup vault** (~$0.44/month power).
>
> **Only Purchase Needed (~$80 total):**
> - **be quiet! Pure Power 12 650W** (ATX 3.1, 80 Plus Gold, non-modular, ~$80) → installed in the **24/7 basement Intel rackmount server** for higher low-load idle efficiency (~70–75% at 13–20 W), freeing up the existing PSU for the garage box.
> - **DDR4 Split ($0 — reuses existing 4×16 GB kit):**
>   - **2× 16 GB (32 GB)** in the **24/7 basement Intel server** (clean dual-channel, saves ~2–4 W idle vs. 4 DIMMs, ample headroom over the ~6–10 GB Docker stack + all-flash ZFS ARC).
>   - **1× 16 GB** in the **garage Ryzen 3800X** backup box.
>   - **1× 16 GB** kept as a cold spare.
> - **Reused at $0:** Ryzen 7 3800X + mATX AM4 motherboard (6 SATA + M.2), freed PSU, old ATI GPU, spare mATX case, **1TB Sabrent Rocket NVMe** (from `pc-node-05`) for `uCore` (`bootc`) OS boot, **2× 2TB Crucial MX500s** as a ZFS `special` vdev mirror (faster metadata/scrubs so nightly runs finish sooner), garage Ethernet switch, and **4× 4TB IronWolf `ST4000VN008`** drives.
> - **3-2-1-1 Role Split:** Basement Intel (24/7 all-flash primary) → Garage Ryzen (~10.9 TiB ZFS RAIDZ1 pull-only cyber-vault, offline ~22 hrs/day, zero-egress restores) → AWS S3 Object Lock + Deep Archive (small crown-jewel geographic offsite copy for fire/flood/tornado, kept lean at pennies/month).

#### Power Baseline (`ST4000VN008`, 5900 RPM)

| State | Per Drive (Spec) | 4 Drives (DC) | Est. Wall Draw (incl. PSU loss) | Est. Cost ($0.12/kWh) |
| :--- | :---: | :---: | :---: | :---: |
| **Active (R/W)** | ~4.8 W | ~19.2 W | ~21–23 W | — |
| **Idle (spinning)** | ~3.95 W | ~15.8 W | **~18–20 W** | **~$1.55–$1.75/mo** (~$19–$21/yr) |
| **Standby (spun down)** | ~0.5 W | ~2.0 W | **~2.5 W** | **~$0.22/mo** |

- **Spin-down reality:** In an active Linux host (ZFS, Docker, SMART polling, Prometheus), spinning drives rarely stay asleep—budget for the ~18–20 W spinning idle figure. In a dedicated backup NAS (nightly syncs + Time Machine only), HDD hibernation works reliably.
- **Platform C-state caveat (Intel builds):** Native motherboard SATA ports allow deep CPU package C-states (C8/C10). Adding a non-ASPM PCIe SATA controller or enterprise SAS HBA can block deep C-states and silently add **10–25 W** of idle draw on top of the drives.

#### Options Evaluated for Deploying the 4× IronWolfs

| Dimension | Option A: In Main Server (24/7) | Option B: New 4-Bay Commercial NAS (24/7) | Option C: Repurposed Ryzen 3800X Garage Box (RTC Wake) |
| :--- | :--- | :--- | :--- |
| **Upfront Hardware** | **$0** *(needs 4× 3.5" bays + native SATA)* | **$500–$600** *(~17.5-yr power payback vs. owned Ryzen; avoid newer Synology Plus drive locks)* | **~$80 total** *(be quiet! Pure Power 12 650W upgrades 24/7 Intel PSU; reuses existing 4×16 GB DDR4 split 2×16 GB Intel / 1×16 GB Ryzen / 1×16 GB spare, plus Ryzen 3800X, mATX board, freed PSU, old ATI GPU, spare $0 mATX case)* |
| **Net Power Impact** | +18–20 W spinning (~$1.65/mo) | ~28–33 W spinning / ~12–17 W hibernating (~$1.30–$2.90/mo; roughly a wash replacing DS713+) | **~5 W avg (~$0.44/mo)** *(~60 W × ~2 hrs/night; off ~22 hrs/day)* |
| **Failure Domain & Security** | Same chassis/room as primary flash pool *(no DR or ransomware gain)* | Off-host garage DR (~10.9 TiB usable) + optional offsite DS713+ *(caveat: 2013 DS713+ capped at DSM 7.1.1)* | **Strongest local DR + ransomware isolation:** physically powered off 22+ hrs/day + **pull-based** backups (main server holds zero credentials to the backup box) |
| **Best Fit** | Bulk **active** workloads (24/7 NVR, media library) | Compact turnkey appliance / 24/7 SMB & Time Machine | **Preferred backup tier:** zero-egress ~10.9 TiB ZFS backup target managed with the same `uCore` (`bootc`) + `syncoid` tooling |

#### Scheduled Pull-Based Backup Design (Option C — RTC Wake)

- **Mechanism:** Enable **BIOS RTC Alarm** (or Linux `rtcwake`) so the motherboard's battery-backed Real-Time Clock powers the garage Ryzen box on automatically every night (e.g., 02:00) without needing Wake-on-LAN packets across switches/VLANs.
- **Pull-only ransomware isolation:** On boot, a `systemd` timer/service on the garage box initiates **pull** replication (`syncoid` ZFS send/recv and/or `restic`) *from* the basement server using a restricted read-only SSH key, takes a local ZFS snapshot, optionally runs a monthly `zpool scrub` (waiting for completion), sends a heartbeat/success ping (`ntfy` / watchdog), and executes `poweroff`. The basement server never has SSH or write access to the garage box.
- **Operational guardrails:**
  - Ensure airflow across the 4× IronWolf drives inside the spare case during nightly syncs/scrubs.
  - Monitor missed nightly runs via the existing off-prem watchdog / `ntfy` alert so a garage power outage or hung boot is caught immediately.
  - Keep hourly macOS Time Machine on the DS713+ (or on the basement server) if 24/7 availability is wanted, since the RTC-wake box is intentionally offline during the day.

> [!NOTE]
> **Backup & Retirement Decisions (2026-12-29):**
> - **Retire Synology DS713+:** Evaluated deploying the 2013 DS713+ (capped at DSM 7.1.1) offsite at a family member's house over UDM-Pro OpenVPN, and decided to retire it instead. With `intel-server` (live flash) → `garage-nas` (10.9 TiB pull-only offline vault) → AWS S3 Object Lock + Deep Archive, the 2 TB EOL NAS adds remote-maintenance overhead without meaningful resilience gain.
> - **Time Machine → `intel-server`:** Move `nix-mac` hourly Time Machine backups to native uCore `smb.service` on `intel-server` (`tank/apps/timemachine`, 2 TB ZFS quota, codified in `host/samba/smb.conf`). Placing it under `tank/apps` automatically includes it in Sanoid snapshots and `garage-nas` nightly pulls.
> - **Google Drive Owned Backup (`rclone`):** Because macOS FileProvider (`~/Library/CloudStorage`) cannot be reliably backed up by Time Machine (and only stores stub pointers for native Google Docs/Sheets), add a nightly `rclone` job directly on `intel-server` pulling from Google Drive's API (exporting Docs/Sheets/Slides to real files) into ZFS → `garage-nas`.

#### Cloud (AWS S3) vs. Local Storage Breakeven (`us-east-2`, $0.12/kWh)

| Local Option (~11 TB Usable) | Monthly TCO | Beats S3 Standard (~$23.55/TB/mo) | Beats Glacier Instant/Flex (~$3.70–$4.10/TB/mo) | Beats Glacier Deep Archive (~$1.01/TB/mo) |
| :--- | :---: | :---: | :---: | :---: |
| **Repurposed Ryzen RTC-wake box** (~$25/5yr + ~5 W avg) | **~$0.85/mo** | **~36 GB** | **~220 GB** | **~850 GB** |
| **IronWolfs in main server** ($0 hw + ~18 W) | ~$1.60/mo | **~70 GB** | **~400 GB** | **~1.6 TB** |
| **New 4-bay garage NAS** ($450/5yr + ~22 W) | ~$9.50/mo | **~400 GB** | **~2.4 TB** | **~9.5 TB** |
| **New 4-bay NAS + new drives** ($900/5yr) | ~$17.00/mo | **~720 GB** | **~4.2 TB** | **~17 TB** |

- **Why S3 stays the offsite winner today:** Below ~10 TB of cold, write-once archives, S3 Glacier Deep Archive costs pennies to a few dollars/month with zero hardware maintenance and true geographic separation (house fire/flood).
- **Why local storage still matters beyond privacy:** High-churn workloads (Time Machine, rolling NVR footage, active ZFS snapshots) cannot use Glacier's 90–180 day minimum storage tiers and get pushed to S3 Standard; LAN restores are instant and **$0 egress** (vs. **$90/TB** S3 internet egress + retrieval fees); and local storage stays available when WAN/cloud access is down.

#### Revisit Triggers (When to Un-Shelf the IronWolfs)

1. **Ransomware-isolated local backup tier (available now)** → build Option C (Ryzen 3800X + RTC wake + pull-based `syncoid`/ZFS) for ~$15–$30 (1× used DDR4 stick) and ~$0.44/mo power.
2. **Multi-TB active storage demand** (media library or multi-week 24/7 NVR retention) → install 1–4 drives in the main server.
3. **24/7 continuous NVR write wear** → drop a single IronWolf into the main server to absorb continuous video writes off the MX500 SSDs.
4. **Garage DS713+ drive or chassis failure** → use shelved 4TB IronWolfs as zero-cost drop-in replacements (or retire the DS713+ into Option C).

### Rack Power & Network Cabling Changes

> [!NOTE] Cabling Timing (Parallel Build vs. Final Cutover)
> During the parallel build (Phases 1–4), `pc-node-04` stays plugged into `ups-storage` (`ups-02`) and `omni-server` keeps monitoring `ups-rack` (`ups-01`) so the live cluster (`sm-node-02`/`03`) is untouched. Moving `pc-node-04` AC power and the `ups-rack` USB cable onto `ups-rack` happens together in **Phase 5 (Post-Cutover Decommission)** as a single ~2-minute re-cable after all apps are verified live on `pc-node-04`.

1. Plug `pc-node-04` AC power into `ups-rack` (`ups-01`) and retire `ups-storage` (`ups-02`) *(Phase 5)*.
2. Move the `ups-rack` USB cable from `omni-server` directly to a USB port on `pc-node-04` so NUT (`upsd`) runs directly on the single host *(Phase 5)*.
3. Connect `pc-node-04`'s Intel X520 10G SFP+ port to the single active `USW-Aggregation` via DAC (with appropriate VLAN tagging for LAN/IoT/Camera access).

---

## 5. AWS Hybrid Integration Architecture (Low/Zero Incremental Cost)

This design integrates directly with the AWS Mini Enterprise foundation in [[420-aws-mini-enterprise-architecture|docs/420]] and stays inside the **< $10/month** cost guardrails in [[421-aws-lab-cost-guardrails|docs/421]].

| Hybrid Capability | AWS & On-Prem Components | Est. Monthly Cost | Enterprise Pattern Practiced |
| :--- | :--- | :---: | :--- |
| **1. Hybrid Server Management** | **AWS SSM Hybrid Activation** (`amazon-ssm-agent` baked into custom `uCore` `bootc` image, registered as `mi-*` in `acct-aws-homelab-prod`): Session Manager (CloudTrail-audited shell + `lazydocker` with zero open SSH ports), **State Manager Association** (scheduled Compose drift reconciliation & compliance), Inventory, SSM Parameter Store (Standard tier with `alias/aws/ssm`). *OS patching is handled declaratively by weekly GitHub Actions `bootc` image rebuilds + Trivy CVE scans.* | **$0/mo base** *(June 2026 removed paid Advanced Instances fee; pennies pay-as-you-go for active sessions/commands; Standard Parameter Store is free)* | Managing immutable on-prem Linux fleets alongside EC2 using a unified AWS cloud control plane, Golden Image CI/CD, and runtime secrets injection |
| **2. Keyless Cloud Auth** | **AWS IAM Roles Anywhere**: Local OpenSSL / `step-ca` X.509 CA uploaded as Trust Anchor; `aws_signing_helper` mints temporary STS credentials for `pc-node-04` | **$0.00/mo** *(avoids AWS Private CA's $50–$400/mo fee)* | Eliminating all long-lived static IAM user keys on on-prem servers ([[420-aws-mini-enterprise-architecture\|docs/420]] Phase 5) |
| **3. Encrypted Off-Site DR** | **Object-Locked S3 + Immich Deep Archive**: Nightly `restic` / `pg_dump` encrypted with `age` to S3 + monthly Immich Deep Archive tarballs ([[504-immich-photo-backup\|docs/504]]) | **~$0.50–$2.00/mo** *(already budgeted)* | Immutable ransomware-resilient cloud backups with Governance/Compliance Object Lock |
| **4. Zero-Port GitOps Deploy** | **GitHub Actions OIDC → `ssm:SendCommand`** (immediate Compose push on PR merge) + **AWS SSM State Manager Association** (scheduled drift self-healing back to `main`: `git pull` + `docker compose up -d --remove-orphans`) + **GitHub Actions → GHCR → `bootc`** (weekly atomic OS image updates) | **$0/mo** | Secure CI/CD push + periodic drift reconciliation + Golden Image OS updates to private on-prem hosts without opening inbound firewall ports or running a 24/7 runner |
| **5. Off-Prem Watchdog & Logs** | **CloudWatch Logs** (`auth.log`, NUT UPS events, backup logs, 14-day retention) + **EventBridge / Lambda / SNS** dead-man's switch | **$0.00–$0.50/mo** *(within 5 GB/mo CW free tier)* | Out-of-band alerting when house power or internet drops and local `ntfy`/Alertmanager cannot send |
| **6. Hybrid Networking** | **UDM-Pro WireGuard** (with Cloudflare DDNS + Apple On-Demand) for 24/7 private access; **Site-to-Site IPsec/BGP VPN (UDM-Pro ↔ TGW) + Route 53 Resolver** strictly in disposable `acct-aws-sandbox-lab` roots | **$0.00/mo idle** *(< $1/session when spun up & destroyed same day)* | Enterprise hybrid DNS and BGP routing without paying ~$32–$36/mo idle NAT/TGW fees ([[420-aws-mini-enterprise-architecture\|docs/420]] Phase 6) |

---

## 6. Proposed Declarative Repository Layout

All host provisioning, configuration management, container stacks, and cloud infrastructure stay codified under `personal-technology`:

```text
personal-technology/
├── .github/workflows/
│   └── build-bootc-fleet.yml          # Weekly matrix build + Trivy CVE scan + signed push to GHCR (uCore + Bazzite)
├── host/
│   ├── bootc/
│   │   ├── ucore/
│   │   │   ├── Containerfile          # FROM ghcr.io/ublue-os/ucore:stable + ssm-agent, nut, sanoid, lazydocker
│   │   │   └── rootfs/                # Declarative /etc & systemd units baked into the server image
│   │   └── bazzite/
│   │       └── Containerfile          # FROM ghcr.io/ublue-os/bazzite-nvidia:stable + custom gaming/library tooling
│   ├── ignition/
│   │   ├── intel-server.bu            # Butane config (mdadm RAID1 NVMe root, SSH key, static net, bootc rebase)
│   │   └── garage-nas.bu              # Butane config (Sabrent NVMe root, RTC-wake pull timer, bootc rebase)
│   └── compose/
│       ├── core/                      # Reverse proxy (Caddy + CF DNS-01 wildcard TLS), NUT exporter
│       ├── monitoring/                # Prometheus, Grafana, Alertmanager, ntfy, cAdvisor
│       ├── home-automation/           # Home Assistant, ha-mcp, (future: Mosquitto, Zigbee2MQTT)
│       ├── media-photos/              # Immich (server, ML, postgres, valkey), Frigate
│       └── apps/                      # Actual Budget, CUPS AirPrint, TeslaMate
├── bootstrap/
│   ├── aws/                           # Phase 0 Budgets, Anomaly Detection, S3 backups, OIDC (docs/421)
│   ├── aws_organization/              # Orgs, OUs, SCPs, IAM Identity Center, Control Tower (docs/420)
│   └── aws_aft/                       # Account Factory for Terraform (docs/420)
└── terraform/
    └── unifi/                         # UniFi VLANs, DHCP, firewall rules
```

*(Never commit plaintext `.env` files, private X.509 keys, or secrets to Git — render runtime secrets from AWS SSM Parameter Store or local encrypted stores excluded via `.gitignore`.)*

---

## 7. Phased Migration & Cutover Runbook (Zero Data Loss, Near-Zero HA Downtime)

### Phase 0 — Pre-Migration Backups & Verification *(CRITICAL)*

> [!CAUTION]
> **Complete Phase 0 *before* isolating `pc-node-04`.** Once `pc-node-04` leaves the cluster, Ceph `builtin-ssd-pool` (`size: 3`, `min_size: 2`) runs `active+degraded` across the 2 remaining SSD hosts (`sm-node-02` and `sm-node-03`) with zero additional host fault tolerance during the parallel build window. Additionally, **Immich has NO automated backup CronJob yet** ([[504-immich-photo-backup|docs/504]] Phase 4 is unbuilt) — verify all exports off-cluster before touching any node.

1. **Verify all 8 existing CronJobs have fresh successful runs:**
   - `backups/backup-cluster-state` & `backup-cluster-state-nas`
   - `backups/backup-postgres-databases` & `backup-postgres-databases-nas`
   - `finance/backup-actual-budget` & `backup-actual-budget-nas`
   - `home-automation/backup-home-assistant` & `backup-home-assistant-nas`
2. **Export unbacked / manual state off-cluster:**
   - **Immich:** `pg_dump` `immich-postgres` and archive/rsync `/usr/src/app/upload` (`immich-library` PVC) to the Synology NAS (`10.0.1.223`).
   - **Monitoring / `ntfy` / CUPS:** Export Grafana dashboard JSONs (already in Git under `kubernetes/infrastructure/monitoring/dashboards/`), `ntfy` auth/cache DB if desired, and CUPS printer definitions (`/etc/cups/printers.conf`).
3. **Run a restore verification drill:** Confirm access to the offline `age` key/passphrase and test-decrypt one NAS archive before touching node power.
4. **Confirm network independence:** Verify UDM-Pro DHCP, DNS, and Cloudflare/WAN routing have zero dependency on any in-cluster pod.

### Phase 1 — Isolate `pc-node-04` While Keeping HA Live (Parallel Build Prep)

1. **Verify control-plane & Ceph survivability before touching `pc-node-04`:**
   - Confirm `sm-node-02` and `sm-node-03` are `Ready` (`pc-node-04` is a worker-only node, so `sm-node-02` + `sm-node-03` retain 2/3 `etcd` quorum).
   - Confirm at least 2 of 3 Ceph MONs are scheduled off `pc-node-04` (on `sm-node-02`, `sm-node-03`, or `pc-node-05`).
   - Confirm `builtin-ssd-pool` is `HEALTH_OK` so `sm-node-02` + `sm-node-03` satisfy `min_size: 2` while `pc-node-04` is out.
2. **Prevent Ceph rebalance churn and drain `pc-node-04`:**
   - In the Rook Ceph toolbox, set `ceph osd set noout` so Ceph does not backfill `pc-node-04`'s OSDs onto the remaining nodes.
   - Run `kubectl cordon pc-node-04` and `kubectl drain pc-node-04 --ignore-daemonsets --delete-emptydir-data`.
   - Confirm Home Assistant is `Running` on `sm-node-02` or `sm-node-03` and still polling Refoss EM16P/EM06P + Lennox S40.
3. **Power off *only* `pc-node-04` and prep drives:**
   - Leave `sm-node-02`, `sm-node-03`, `pc-node-05`, `omni-server`, and `ups-storage` running.
   - Leave `pc-node-04` plugged into `ups-storage` for now, unplug its 4 old spinning HDDs and 80GB Intel 320 Talos boot SSD (label and shelve intact as cold rollback), and install the 4th SMART-verified 2TB Crucial MX500 pulled from already-parked `sm-node-01`.
4. **Expected cluster state during Phases 2–4:** Ceph will report `HEALTH_WARN` (`noout` flag set + degraded PGs on 2/3 replicas) while continuing to serve normal read/write I/O for Home Assistant and all live cluster workloads.

### Phase 2 — `uCore` (`bootc`) Golden Image, Butane/Ignition & ZFS Bootstrap

*(Home Assistant stays online on the Talos cluster throughout this phase.)*

1. Build and sign the custom `uCore` (`bootc`) OCI image via GitHub Actions (`Containerfile` layering `amazon-ssm-agent`, `nut`, `sanoid`/`syncoid`, `lazydocker`, and base `systemd` units onto `ghcr.io/ublue-os/ucore:stable`) and publish to GHCR.
2. Transpile `intel-server.bu` to Ignition JSON, boot the Fedora CoreOS Live ISO, and run `coreos-installer` targeting the mirrored **1TB Crucial P3 Plus + P3 NVMes** (`mdadm` RAID1); first boot auto-rebases onto the signed GHCR `uCore` image.
3. Inspect block devices (`lsblk -o NAME,SIZE,MODEL,SERIAL,WWN`), verify none of the shelved disks are attached, and wipe stale Ceph BlueStore labels on the 4× MX500s (`wipefs -a` / `blkdiscard`).
4. Create ZFS pool `tank` (4× MX500 RAIDZ1 or striped mirrors) using `/dev/disk/by-id/...` names, create datasets under `tank/apps/*` and `tank/backups`, and verify `sanoid` snapshots.

### Phase 3 — Immutable Host Verification & Platform Services

1. Verify the baked-in `uCore` (`bootc`) host baseline:
   - Firewalld / SSH key-only auth, `bootc-fetch-apply-updates.timer` staged rollouts, SELinux enforcing, time sync.
   - Docker Engine + Compose plugin (built into `uCore`, with `:Z`/`:z` SELinux labels on Compose bind mounts and capped log rotation).
   - NUT (`upsd` + `upsmon`) pre-configured in the image for `ups-rack` (physical USB cable moves in Phase 5, so `omni-server` continues monitoring `ups-rack` until decommission).
   - Reverse proxy (Caddy with Cloudflare DNS-01 wildcard TLS for `*.bar2sek.com`) staged and tested over LAN and UDM-Pro WireGuard before cutting over live hostnames from Kubernetes.
   - Nightly `restic` / `pg_dump` backup timers targeting Garage Synology NAS (`10.0.1.223`) / Garage Ryzen NAS and AWS S3.

### Phase 4 — Stateful App Cutover & Verification (One Stack at a Time, ~2–5 Min HA Gap)

Bring services up sequentially on `pc-node-04`, cutting over state from the live cluster and verifying health at each step:

1. **Home Assistant + `ha-mcp` (~2–5 minute downtime):**
   - Pre-pull container images and stage the Compose stack on `pc-node-04` (stopped).
   - Scale down `home-assistant` and `ha-mcp` in Kubernetes (`replicas=0`) so SQLite flushes its `-wal` cleanly with zero torn writes.
   - Copy the live `/config` directory (including `home-assistant_v2.db` up to the current minute) straight into `tank/apps/home-assistant`.
   - Start the Compose stack on `pc-node-04`, switch its LAN/UDM-Pro DNS proxy route, and verify Refoss EM16P/EM06P local RPC polling, Lennox S40 integration, and Energy dashboard continuity.
2. **Actual Budget:** Scale down in Kubernetes, sync/restore budget files, start in Compose, and verify sync.
3. **Direct Entra ID OIDC (`bootstrap/azure/entra.tf`):** Add Entra ID app registrations for Grafana and Immich (reusing the zero-downtime secret rotation ring in [[415-entra-client-secret-rotation|docs/415]]). Do not migrate Authentik.
4. **Monitoring & Alerting (`prometheus`, `grafana`, `alertmanager`, `cadvisor`, `nut-exporter`, `ntfy`):** Verify direct Entra ID OIDC login to Grafana, cAdvisor container status/resource panels, `lazydocker` on the host, and phone alert delivery via `ntfy` (final 24h post-consolidation wattage verification happens after Phase 5 powers off the legacy nodes).
5. **Immich:** Scale down Kubernetes Immich before taking a final `pg_dump` + rsync delta of `immich-library` so no recent uploads are missed, restore into `tank/apps/immich`, switch Immich OAuth to direct Entra ID OIDC (web + iOS `app.immich:///oauth-callback`), verify iOS app upload, and wire automated NAS + S3 Deep Archive backups (completing [[504-immich-photo-backup|docs/504]] Phase 4). Once Grafana and Immich direct Entra OIDC logins are verified, retire the legacy Authentik Entra app registration and `auth.bar2sek.com` DNS/tunnel routes.
6. **CUPS AirPrint:** Restore printer config and test print from iOS/macOS.
7. **Frigate & TeslaMate:** Deploy when ready ([[507-frigate-nvr-cameras|docs/507]]).

### Phase 5 — Decommission Legacy Cluster & Rack Re-Cabling (Post-Cutover)

1. Once all 24/7 workloads (especially Home Assistant, Immich, Actual Budget, and Monitoring) are verified healthy on `pc-node-04` with automated NAS + S3 backups succeeding, run `just lab-down` ([[112-cluster-cold-stop-start|docs/112]]) on the remaining Talos nodes (`sm-node-02`, `sm-node-03`, `pc-node-05`) so their disks stay cleanly frozen as a cold-rollback snapshot (2/3 Ceph replicas remain intact on `sm-node-02` + `sm-node-03`).
2. Power off `omni-server`, `ups-storage` (`ups-02`), and the second `USW-Aggregation` switch. Retire the legacy Cloudflare Tunnel, Access applications, and public tunnel CNAMEs in `infra-cloud-deployments/terraform/cloudflare` (keeping Cloudflare DNS, DNS-01 wildcard cert token, and Email Routing).
3. Briefly power down `pc-node-04` (~2 minutes) to move its AC power onto `ups-rack` (`ups-01`) and connect the `ups-rack` USB cable directly to `pc-node-04`. *(Optionally read the Refoss `Furnace Room (9)` wattage during this brief window to record the true network-only baseline.)*
4. Power `pc-node-04` back on, verify NUT (`ups-rack` telemetry) and Home Assistant auto-start cleanly, and confirm Refoss `Furnace Room (9)` 24h average drops to **~190–205 W**.

### Phase 6 — AWS Hybrid Integration

1. Finish [[420-aws-mini-enterprise-architecture|docs/420]] Phases 0–4 (`acct-aws-homelab-prod` under the $10/month budget in [[421-aws-lab-cost-guardrails|docs/421]]).
2. Register the Intel server with **AWS SSM Hybrid Activation**, verify `aws ssm start-session` (`lazydocker` / shell) via `aws sso login`, and configure **State Manager Association** (scheduled Git/Compose drift reconciliation & compliance), Inventory, and Parameter Store secrets. *(OS patching is already handled by the weekly GitHub Actions `bootc` Golden Image pipeline.)*
3. Deploy local X.509 CA + **IAM Roles Anywhere** Trust Anchor, migrate S3 backup jobs off static IAM keys (`aws_signing_helper`), and wire **GitHub Actions OIDC → `ssm:SendCommand`** deployment.
4. Add the lightweight EventBridge/Lambda/SNS off-prem dead-man's switch.

### Phase 7 — Reclaim `pc-node-05` as Standalone Gaming Desktop

1. Remove `pc-node-05`'s 2× 4TB IronWolf HDDs (move to the garage Ryzen 3800X pull-backup NAS ZFS RAIDZ1 pool), 240GB Kingston SQ500S3 SATA SSD (shelve as cold spare), 1TB Crucial P3 NVMe (paired with the 1TB Crucial P3 Plus for mirrored `uCore` `bootc`/Docker OS on the 24/7 Intel server), and 1TB Sabrent Rocket NVMe (moves to the garage Ryzen 3800X NAS as its `uCore` `bootc` OS boot drive).
2. Run **4TB all-Sabrent TLC NVMe** in `pc-node-05` for bare-metal **Bazzite (`bootc`, NVIDIA)** gaming with the RTX 4070 (powered on only when gaming, built in the same GitHub Actions Universal Blue `bootc` fleet pipeline as the two `uCore` servers, and reusing existing Bazzite Steam/Battle.net/DevilutionX automation): **2× 2TB Sabrent NVMe** (pulled from decommissioned `sm-node-01` and `sm-node-02`, wiped of old Ceph BlueStore labels via `wipefs -a`) for OS + game library. *(Garage Ryzen NAS boots `uCore` `bootc` off the freed 1TB Sabrent Rocket NVMe and uses 2× 2TB Crucial MX500s as a ZFS `special` vdev mirror on its 4× IronWolf RAIDZ1 pool; the old 2× 180GB Intel 335s are retired to cold spares.)*

---

## 8. Related Documents

- [[101-hardware-inventory|101 - Hardware Inventory & Cluster Roles]]
- [[109-ups-power-monitoring-nut|109 - Phase 4: UPS Power Resiliency & NUT Monitoring]]
- [[110-ephemeral-var-migration|110 - /var Migration & Storage Reshuffle]] *(Ceph label wipe cautions)*
- [[112-cluster-cold-stop-start|112 - Cluster Cold Stop & Start (`lab-down` / `lab-up`)]]
- [[114-sm-node-01-sata-fault-osd6|114 - sm-node-01 SATA Fault (`osd.6`)]]
- [[307-garage-synology-dr-time-machine|307 - Garage Synology NAS: Tier-3 Local DR & Time Machine]]
- [[407-azure-entra-id-authentik-federation|407 - Entra ID & Authentik Federation (Scheduled for Retirement)]]
- [[415-entra-client-secret-rotation|415 - Entra ID Client Secret Rotation]]
- [[420-aws-mini-enterprise-architecture|420 - AWS Mini Enterprise: Low-Cost Control Tower & AFT Architecture]]
- [[421-aws-lab-cost-guardrails|421 - AWS Lab Cost Guardrails (Phase 0)]]
- [[504-immich-photo-backup|504 - Immich: Owned Photo Library]]
- [[505-home-assistant-smart-home|505 - Home Assistant Smart Home Platform]]
- [[507-frigate-nvr-cameras|507 - Frigate NVR: Local Cameras & Object Detection]]
