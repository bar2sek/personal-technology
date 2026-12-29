# ==============================================================================
# Local Split-Horizon DNS Records (UniFi Dream Machine Pro)
# ==============================================================================
# Resolves internal homelab endpoints directly across the local network while
# preserving full browser-trusted Let's Encrypt wildcard TLS via Caddy.
#
# IPv6 leak rule: the UDM only answers the record types it holds and forwards
# every other query upstream. A name that ALSO exists in the public Cloudflare
# zone must therefore be a CNAME to a local-only *.home.arpa target (A only):
# A queries get CNAME + private IP, AAAA queries get CNAME + no answer, so
# clients never receive Cloudflare's IPv6 addresses. Names with no public
# record (gaming, printer) can stay plain A records.
# Runbook: docs/205-split-horizon-dns-ipv6-leak.md

# --- Local-only target (RFC 8375 home.arpa: never resolvable publicly) ---

resource "unifi_dns_record" "ingress_target" {
  name        = "ingress.home.arpa"
  record_type = "A"
  value       = var.ingress_vip
  ttl         = "300s"
}

# --- Reverse-proxied apps (CNAME -> ingress.home.arpa -> intel-server Caddy) ---

resource "unifi_dns_record" "grafana" {
  name        = "grafana.${var.public_domain}"
  record_type = "CNAME"
  value       = unifi_dns_record.ingress_target.name
  ttl         = "300s"
}

resource "unifi_dns_record" "immich" {
  name        = "immich.${var.public_domain}"
  record_type = "CNAME"
  value       = unifi_dns_record.ingress_target.name
  ttl         = "300s"
}

resource "unifi_dns_record" "photos" {
  name        = "photos.${var.public_domain}"
  record_type = "CNAME"
  value       = unifi_dns_record.ingress_target.name
  ttl         = "300s"
}

resource "unifi_dns_record" "home" {
  name        = "home.${var.public_domain}"
  record_type = "CNAME"
  value       = unifi_dns_record.ingress_target.name
  ttl         = "300s"
}

resource "unifi_dns_record" "ha" {
  name        = "ha.${var.public_domain}"
  record_type = "CNAME"
  value       = unifi_dns_record.ingress_target.name
  ttl         = "300s"
}

resource "unifi_dns_record" "finance" {
  name        = "finance.${var.public_domain}"
  record_type = "CNAME"
  value       = unifi_dns_record.ingress_target.name
  ttl         = "300s"
}

resource "unifi_dns_record" "ntfy" {
  name        = "ntfy.${var.public_domain}"
  record_type = "CNAME"
  value       = unifi_dns_record.ingress_target.name
  ttl         = "300s"
}

# --- Direct local-only hosts (plain A records) ---

resource "unifi_dns_record" "gaming" {
  name        = "gaming.${var.public_domain}"
  record_type = "A"
  value       = var.bazzite_wifi_ip
  ttl         = "300s"
}

resource "unifi_dns_record" "printer" {
  name        = "printer.${var.public_domain}"
  record_type = "A"
  value       = var.printer_ip
  ttl         = "300s"
}
