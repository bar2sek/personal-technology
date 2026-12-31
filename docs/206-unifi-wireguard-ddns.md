---
title: "UDM-Pro Native WireGuard VPN & Cloudflare Dynamic DNS"
date: 2026-12-29
tags:
  - homelab/networking
  - unifi/wireguard
  - cloudflare/ddns
  - terraform/unifi
  - remote-access
status: evergreen
aliases:
  - "UDM-Pro WireGuard & Cloudflare DDNS"
  - "Homelab WireGuard Remote Access"
---

# 🔐 UDM-Pro Native WireGuard VPN & Cloudflare Dynamic DNS

This runbook documents the declarative, zero-SaaS remote access architecture centered on the **UniFi Dream Machine Pro (UDM-Pro)** native WireGuard VPN server and **Cloudflare Dynamic DNS**. Traveling Apple devices (`nix-mac`, iPhone, iPad) connect automatically via WireGuard **On-Demand** and resolve internal `*.bar2sek.com` HTTPS services seamlessly via UDM-Pro split-horizon DNS and Caddy's wildcard Let's Encrypt certificate.

---

## 🏗️ Architecture

```mermaid
graph LR
    subgraph REMOTE["Traveling Devices (Split-Tunnel On-Demand)"]
        MAC["nix-mac<br>10.100.0.2/32"]
        IPHONE["iPhone<br>10.100.0.3/32"]
        IPAD["iPad<br>10.100.0.4/32"]
    end

    CF["Cloudflare DNS (DNS-only / Grey Cloud)<br>vpn.bar2sek.com (A record, TTL 300s)"]
    UDMP["UDM-Pro Gateway (GFiber on Port 11 / wan2)<br>WireGuard UDP 51820 • 10.100.0.1/24<br>Split-Horizon DNS (dnsmasq @ 10.100.0.1)"]
    INTEL["intel-server (10.0.1.96)<br>Caddy Wildcard TLS (*.bar2sek.com)<br>HA • Immich • Actual • Grafana • ntfy"]

    REMOTE -->|"1. Resolve WAN IP"| CF
    UDMP -->|"inadyn DDNS (wan2)"| CF
    REMOTE -->|"2. Encrypted WireGuard (UDP 51820)<br>AllowedIPs: 10.0.0.0/8, 192.168.60.0/24"| UDMP
    UDMP -->|"3. Split-Horizon DNS + Routing"| INTEL
```

### Key Design Decisions
- **Gateway-Centralized VPN (Zero SaaS Dependency):** Replaces Tailscale and Cloudflare Tunnel (`cloudflared`) for personal remote access (see [[115-single-node-hybrid-consolidation]]). Terminating on the UDM-Pro ensures remote access survives `intel-server` reboots and requires no external coordination plane.
- **Cryptographically Silent Endpoint:** WireGuard silently drops unauthenticated UDP packets on port `51820`, leaving no open banner or login surface on the internet.
- **Device-Local Private Keys:** Each client device generates its own WireGuard keypair locally. Only **public keys** are registered declaratively in Terraform (`unifi_wireguard_peer`); client private keys never enter Git, Terraform state, or the UDM-Pro.
- **Split-Tunnel Everyday Default:** `AllowedIPs = 10.0.0.0/8, 192.168.60.0/24` sends only homelab/LAN traffic and `*.bar2sek.com` DNS over the tunnel while keeping general internet traffic and visited-network local devices (printers, hotel captive portals) direct.

---

## 📦 Declarative Codification

### 1. Cloudflare DNS Record (`infra-cloud-deployments`)
Managed in the `infra-cloud-deployments` repository (`terraform/cloudflare/main.tf`, resource `cloudflare_record.vpn_dns`):
- **Record:** `vpn.bar2sek.com` (`A`, `ttl = 300`, `proxied = false` — Cloudflare's orange proxy only handles HTTP/HTTPS and breaks WireGuard UDP).
- **Ownership Split:** Seeded with RFC 5737 placeholder `192.0.2.1` and `lifecycle { ignore_changes = [content] }` so UDM-Pro DDNS owns the live WAN IP without Terraform drift.

### 2. UDM-Pro DDNS, WireGuard Server & Peers (`personal-technology`)
Managed in `terraform/unifi/vpn.tf` (with variables in `terraform/unifi/variables.tf` and outputs in `terraform/unifi/outputs.tf`):
- **`unifi_dynamic_dns.cloudflare_vpn`:** Configures native UDM-Pro Cloudflare DDNS on `interface = "wan2"` using a dedicated least-privilege Cloudflare API token stored in gitignored `terraform.tfvars` (`cloudflare_ddns_token`).
- **`unifi_vpn_server.wireguard`:** Enables `Homelab WireGuard` on `10.100.0.1/24`, UDP `51820`, bound to `wan2`, pushing `dns.servers = ["10.100.0.1"]`.
- **`unifi_wireguard_peer.devices`:** Registers peers from `var.wireguard_peers` (`nix-mac` `.2`, `iphone` `.3`, `ipad` `.4`).

### 3. macOS Client (`nix-mac`)
- Native Mac App Store WireGuard app (`1451685025`) is declared via `homebrew.masApps` (with `mas` in `homebrew.brews`) in `nix-mac/templates/darwin.nix`.

---

## 📱 Client Configuration & Apple On-Demand

Each device generates its own `PrivateKey` in the official WireGuard app and uses the UDM-Pro server public key from `just tf unifi output wireguard_server_public_key`:

```ini
[Interface]
PrivateKey = <DEVICE_LOCAL_PRIVATE_KEY>
Address = 10.100.0.X/32
DNS = 10.100.0.1, bar2sek.com

[Peer]
PublicKey = <UDMP_SERVER_PUBLIC_KEY>
Endpoint = vpn.bar2sek.com:51820
AllowedIPs = 10.0.0.0/8, 192.168.60.0/24
PersistentKeepalive = 25
```

- **Peer IP Allocation:** `nix-mac` = `10.100.0.2/32`, `iphone` = `10.100.0.3/32`, `ipad` = `10.100.0.4/32`.
- **On-Demand Rules:**
  - **iPhone / iPad:** Cellular **ON**, Wi-Fi **ON** (*Except these SSIDs* → home Wi-Fi SSID).
  - **Mac (`nix-mac`):** Wi-Fi **ON** (*Except these SSIDs* → home Wi-Fi SSID); leave **Ethernet OFF** so docking onto home Ethernet does not loop back over WAN.

---

## ✅ Verification

1. **Verify DDNS updated off the `192.0.2.1` placeholder** (querying Cloudflare's authoritative NS directly):
   ```bash
   dig +short vpn.bar2sek.com @emily.ns.cloudflare.com
   ```
2. **Verify off-LAN cellular routing & split-horizon DNS:**
   - Disable Wi-Fi on iPhone → confirm WireGuard On-Demand connects and shows a recent **Latest handshake**.
   - Open `https://ha.bar2sek.com` and `https://immich.bar2sek.com` → confirm trusted Let's Encrypt TLS certificate and app load (verified 2026-12-29).

---

## 🛠️ Troubleshooting & Gotchas

- **GFiber uses `wan2` (Port 11 SFP+), not `wan` (Port 9 RJ45):** Binding `unifi_dynamic_dns` or `unifi_vpn_server` to `interface = "wan"` puts them on the unused Port 9 RJ45 interface and leaves GFiber without DDNS. Always target `wan2`.
- **Cloudflare API Token requires BOTH `Zone: DNS: Edit` AND `Zone: Zone: Read`:** UDM-Pro's `inadyn` client looks up the Zone ID for `bar2sek.com` before updating `vpn.bar2sek.com`. Scope both permissions strictly to `bar2sek.com`. Note that `inadyn` may take 2–3 minutes on its initial poll cycle to flip the record.
- **Apple Split-Tunnel DNS requires the match domain (`10.100.0.1, bar2sek.com`):** With split-tunnel `AllowedIPs`, iOS/iPadOS/macOS will ignore the VPN DNS server for public-looking domain names unless `bar2sek.com` is appended after `10.100.0.1` in the `DNS` field. Using `10.100.0.1` (the WireGuard gateway) rather than `10.0.1.1` avoids cross-interface DNS firewall friction.
- **iCloud Private Relay:** If enabled in Safari on iOS/macOS, Private Relay can bypass local split-horizon DNS in Safari. Pause Private Relay or verify DNS match domain behavior if Safari fails while direct IP (`http://10.0.1.96:8123`) succeeds.
- **Don't paste the server public key into a peer entry:** Each entry in `var.wireguard_peers` (`terraform.tfvars`) must hold that **device's own** public key (copied from the read-only `Public key:` line in the WireGuard app), not `wireguard_server_public_key`. Because macOS WireGuard sets `DNSSupplementalMatchDomains = [""]` whenever `DNS` is configured, a mismatched key that prevents handshakes will also break general DNS resolution until the tunnel is disabled or the key is fixed.
- **UniFi CyberSecure IPS blocking SSH/ICMP over WireGuard:** Rapid SSH/SCP sessions or repeated pings from an admin WireGuard peer (`10.100.0.2`) can trip UniFi CyberSecure IPS (`Scanning Activity` / `ICMP`), silently dropping port 22 and ICMP while HTTPS (`:443`, `:8123`) keeps working. Fix via **Insights → Flows** → filter by `10.100.0.2` → click the blocked flow → **Suppress Signature for Source IP** (keeps IPS active everywhere else; as of `ubiquiti-community/unifi` v0.55, legacy `unifi_setting.ips` does not write to CyberSecure v2 suppressions).
