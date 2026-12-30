# ==============================================================================
# Remote Access: Cloudflare Dynamic DNS & Native WireGuard VPN Server (UDM-Pro)
# ==============================================================================
# Centralizes off-LAN remote access on the UDM-Pro gateway with zero third-party
# VPN control planes. Clients resolve *.bar2sek.com via UDM-Pro split-horizon
# DNS (10.0.1.1) and connect to the WireGuard endpoint at vpn.bar2sek.com:51820.
#
# Cloudflare owns the DNS-only `A` record (infra-cloud-deployments/terraform/cloudflare)
# with `ignore_changes = [content]`; UDM-Pro updates the live WAN IP via DDNS.
# Each client device generates its own WireGuard keypair locally; only public
# keys are registered below via `var.wireguard_peers`.
# ==============================================================================

resource "unifi_dynamic_dns" "cloudflare_vpn" {
  service   = "cloudflare"
  interface = "wan2"
  host_name = "vpn.${var.public_domain}"
  login     = var.public_domain
  password  = var.cloudflare_ddns_token
}

resource "unifi_vpn_server" "wireguard" {
  name    = "Homelab WireGuard"
  enabled = true
  subnet  = var.wireguard_subnet

  dns = {
    enabled = true
    servers = ["10.100.0.1"]
  }

  wan = {
    interface = "wan2"
  }

  wireguard = {
    port = var.wireguard_port
  }
}

resource "unifi_wireguard_peer" "devices" {
  for_each = var.wireguard_peers

  network_id   = unifi_vpn_server.wireguard.id
  name         = each.key
  interface_ip = each.value.interface_ip
  public_key   = each.value.public_key
}
