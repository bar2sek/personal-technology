variable "platform" {
  type        = string
  description = "Abbreviated platform name"
  default     = "uni"
}

variable "env" {
  type        = string
  description = "Deployment environment"
  default     = "prod"
}

variable "domain_suffix" {
  type        = string
  description = "Domain suffix for internal subnets"
  default     = "homelab.local"
}

variable "public_domain" {
  type        = string
  description = "Public domain name for local split-horizon DNS resolution"
  default     = "bar2sek.com"
}

variable "ingress_vip" {
  type        = string
  description = "LAN IP for reverse proxy ingress (Caddy on intel-server)"
  default     = "10.0.1.96"
}

variable "unifi_username" {
  type        = string
  description = "UniFi Controller Admin Username"
}

variable "unifi_password" {
  type        = string
  description = "UniFi Controller Admin Password"
  sensitive   = true
}

variable "unifi_api_url" {
  type        = string
  description = "UniFi Controller API URL"
  default     = "https://10.0.1.1"
}

# --- Default LAN Client Reservations ---

variable "printer_ip" {
  type        = string
  description = "Static IP address for Brother DCP-7065DN laser printer"
  default     = "10.0.1.25"
}

variable "printer_mac_address" {
  type        = string
  description = "MAC address for Brother DCP-7065DN laser printer (USW-24-G2 Port 23)"
  default     = ""
}

variable "bazzite_wifi_mac" {
  type        = string
  description = "Permanent Wi-Fi MAC address for Bazzite gaming PC (wlp13s0)"
  default     = ""
}

variable "bazzite_wifi_ip" {
  type        = string
  description = "Static IP address for Bazzite gaming PC on default LAN Wi-Fi"
  default     = "10.0.1.26"
}

variable "intel_server_mac" {
  type        = string
  description = "Onboard 2.5GbE NIC MAC address for intel-server (enp4s0)"
  default     = ""
}

variable "intel_server_ip" {
  type        = string
  description = "Static IP address for intel-server on default LAN"
  default     = "10.0.1.96"
}

variable "garage_nas_mac" {
  type        = string
  description = "Onboard NIC MAC address for garage-nas (enp42s0)"
  default     = ""
}

variable "garage_nas_ip" {
  type        = string
  description = "Static IP address for garage-nas on default LAN"
  default     = "10.0.1.68"
}

# --- Remote Access: Cloudflare DDNS & WireGuard VPN ---

variable "cloudflare_ddns_token" {
  type        = string
  description = "Scoped Cloudflare API token (Zone:DNS:Edit on bar2sek.com) for UDM-Pro DDNS"
  sensitive   = true
}

variable "wireguard_subnet" {
  type        = string
  description = "WireGuard VPN server subnet in gateway CIDR form (e.g., 10.100.0.1/24)"
  default     = "10.100.0.1/24"
}

variable "wireguard_port" {
  type        = number
  description = "UDP listen port for the UDM-Pro WireGuard server"
  default     = 51820
}

variable "wireguard_peers" {
  type = map(object({
    interface_ip = string
    public_key   = string
  }))
  description = "Map of WireGuard client peers (keyed by device name). Private keys stay on devices."
  default     = {}
}
