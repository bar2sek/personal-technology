# 1. VLAN 10: MGMT-IPMI (Out-of-Band Management & Omni Server)
resource "unifi_network" "mgmt_ipmi" {
  name               = "MGMT-IPMI"
  vlan               = 10
  subnet             = "10.10.10.1/24"
  domain_name        = "mgmt.${var.domain_suffix}"
  setting_preference = "manual"
  multicast_dns      = false

  dhcp_server = {
    enabled = true
    start   = "10.10.10.10"
    stop    = "10.10.10.254"
  }
}

# 2. VLAN 20: K8S-CONTROL (Talos API, Kubelet, etcd)
resource "unifi_network" "k8s_control" {
  name               = "K8S-CONTROL"
  vlan               = 20
  subnet             = "10.10.20.1/24"
  domain_name        = "k8s.${var.domain_suffix}"
  setting_preference = "manual"
  multicast_dns      = false

  # .10-.99 is the static carve-out: Talos VIP (.10), pc-node-04 (.20), MetalLB VIPs (.50-.60).
  # Node IPs .111/.120/.131/.199 sit inside the pool but are fixed-IP reservations (unifi_client
  # below), so the UDM never hands them out. Decision 2026-10-19: docs/201 "VLAN 20 DHCP Pool".
  dhcp_server = {
    enabled = true
    start   = "10.10.20.100"
    stop    = "10.10.20.254"
  }
}

# 3. VLAN 30: K8S-APPS (Application Pods & Workload Network)
resource "unifi_network" "k8s_apps" {
  name               = "K8S-APPS"
  vlan               = 30
  subnet             = "10.10.30.1/24"
  domain_name        = "apps.${var.domain_suffix}"
  setting_preference = "manual"
  multicast_dns      = false

  dhcp_server = {
    enabled = true
    start   = "10.10.30.10"
    stop    = "10.10.30.254"
  }
}

# 4. VLAN 40: CEPH-STORAGE (10G SFP+ Storage Replication MTU 9000)
resource "unifi_network" "ceph_storage" {
  name               = "CEPH-STORAGE"
  vlan               = 40
  subnet             = "10.10.40.1/24"
  domain_name        = "ceph.${var.domain_suffix}"
  setting_preference = "manual"
  multicast_dns      = false

  dhcp_server = {
    enabled = true
    start   = "10.10.40.10"
    stop    = "10.10.40.254"
  }
}

# 5. VLAN 50: K8S-METALLB (LoadBalancer VIP Pool)
resource "unifi_network" "k8s_metallb" {
  name               = "K8S-METALLB"
  vlan               = 50
  subnet             = "10.10.50.1/24"
  domain_name        = "lb.${var.domain_suffix}"
  setting_preference = "manual"
  multicast_dns      = false

  dhcp_server = {
    enabled = false # VIPs allocated by MetalLB / Ingress
    start   = "10.10.50.10"
    stop    = "10.10.50.254"
  }
}

# 6. VLAN 60: TRUSTED-LAN (Workstations, Laptops, Trusted Household Devices)
resource "unifi_network" "trusted_lan" {
  name               = "TRUSTED-LAN"
  vlan               = 60
  subnet             = "192.168.60.1/24"
  domain_name        = "lan.${var.domain_suffix}"
  setting_preference = "manual"
  multicast_dns      = false

  dhcp_server = {
    enabled = true
    start   = "192.168.60.10"
    stop    = "192.168.60.254"
  }
}

# 7. VLAN 90: IOT-SMART-HOME (Isolated Smart Home Devices, Wi-Fi IoT)
resource "unifi_network" "iot_network" {
  name               = "IOT-SMART-HOME"
  vlan               = 90
  subnet             = "10.10.90.1/24"
  domain_name        = "iot.${var.domain_suffix}"
  setting_preference = "manual"
  multicast_dns      = false

  dhcp_server = {
    enabled = true
    start   = "10.10.90.10"
    stop    = "10.10.90.254"
  }
}

# 8. Client Reservations: Default LAN (Active Homelab Fleet)
resource "unifi_client" "brother_printer" {
  mac            = var.printer_mac_address
  name           = "Brother DCP-7065DN"
  fixed_ip       = var.printer_ip
  allow_existing = true
  note           = "Brother Laser Printer on USW-24-G2 Port 23"
}

resource "unifi_client" "bazzite_gaming_pc" {
  mac            = var.bazzite_wifi_mac
  name           = "bazzite-gaming-pc"
  fixed_ip       = var.bazzite_wifi_ip
  allow_existing = true
  note           = "Standalone Bazzite (bootc) Gaming PC (Ryzen 7600 + RTX 4070, Wi-Fi wlp13s0)"
}

resource "unifi_client" "intel_server" {
  mac            = var.intel_server_mac
  name           = "intel-server"
  fixed_ip       = var.intel_server_ip
  allow_existing = true
  note           = "24/7 Single-Node Homelab Server (ASUS PRIME B760M-A AX D4, uCore bootc, 2.5GbE enp4s0)"
}

resource "unifi_client" "garage_nas" {
  mac            = var.garage_nas_mac
  name           = "garage-nas"
  fixed_ip       = var.garage_nas_ip
  allow_existing = true
  note           = "Garage Ryzen 7 3800X Pull-Backup NAS (uCore bootc, enp42s0)"
}

