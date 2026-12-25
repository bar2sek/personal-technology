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
  description = "LAN IP for reverse proxy ingress (Caddy on garage-nas bridge host; moves to Intel server)"
  default     = "10.0.1.68"
}

variable "omni_ip" {
  type        = string
  description = "Static IP address for Sidero Omni bare-metal server"
  default     = "10.10.10.5"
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

variable "omni_mac_address" {
  type        = string
  description = "MAC address for Omni server static DHCP reservation (optional if not yet known)"
  default     = ""
}

variable "sm_node_01_ipmi_mac" {
  type        = string
  description = "sm-node-01 (edge01) Supermicro IPMI BMC MAC"
  default     = ""
}

variable "sm_node_02_ipmi_mac" {
  type        = string
  description = "sm-node-02 (edge02) Supermicro IPMI BMC MAC"
  default     = ""
}

variable "sm_node_03_ipmi_mac" {
  type        = string
  description = "sm-node-03 (main01) Supermicro IPMI BMC MAC"
  default     = ""
}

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

# --- Kubernetes Cluster Nodes (VLAN 20: K8S-CONTROL) ---

variable "sm_node_01_k8s_mac" {
  type        = string
  description = "sm-node-01 10GbE SFP+ interface MAC (eno7np2)"
  default     = ""
}

variable "sm_node_01_k8s_ip" {
  type        = string
  description = "Static IP for sm-node-01 on K8S-CONTROL (VLAN 20)"
  default     = "10.10.20.199"
}

variable "sm_node_02_k8s_mac" {
  type        = string
  description = "sm-node-02 10GbE SFP+ interface MAC (eno7np2)"
  default     = ""
}

variable "sm_node_02_k8s_ip" {
  type        = string
  description = "Static IP for sm-node-02 on K8S-CONTROL (VLAN 20)"
  default     = "10.10.20.120"
}

variable "sm_node_03_k8s_mac" {
  type        = string
  description = "sm-node-03 10GbE SFP+ interface MAC (ens6f0)"
  default     = ""
}

variable "sm_node_03_k8s_ip" {
  type        = string
  description = "Static IP for sm-node-03 on K8S-CONTROL (VLAN 20)"
  default     = "10.10.20.131"
}

variable "pc_node_04_k8s_mac" {
  type        = string
  description = "pc-node-04 (storage-worker) 10G SFP+ interface MAC (enp43s0f0)"
  default     = ""
}


variable "pc_node_04_k8s_ip" {
  type        = string
  description = "Static IP for pc-node-04 on K8S-CONTROL (VLAN 20)"
  default     = "10.10.20.20"
}

variable "pc_node_05_k8s_mac" {
  type        = string
  description = "pc-node-05 (gpu-worker) onboard interface MAC (enp12s0)"
  default     = ""
}

variable "pc_node_05_k8s_ip" {
  type        = string
  description = "Static IP for pc-node-05 on K8S-CONTROL (VLAN 20)"
  default     = "10.10.20.111"
}

# --- Standalone Gaming PC (Default LAN Wi-Fi) ---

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
