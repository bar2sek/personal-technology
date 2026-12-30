output "mgmt_network_id" {
  value       = unifi_network.mgmt_ipmi.id
  description = "ID of MGMT-IPMI network"
}

output "k8s_control_network_id" {
  value       = unifi_network.k8s_control.id
  description = "ID of K8S-CONTROL network"
}

output "k8s_apps_network_id" {
  value       = unifi_network.k8s_apps.id
  description = "ID of K8S-APPS network"
}

output "ceph_storage_network_id" {
  value       = unifi_network.ceph_storage.id
  description = "ID of CEPH-STORAGE network"
}

output "k8s_metallb_network_id" {
  value       = unifi_network.k8s_metallb.id
  description = "ID of K8S-METALLB network"
}

output "trusted_lan_network_id" {
  value       = unifi_network.trusted_lan.id
  description = "ID of TRUSTED-LAN network"
}

output "iot_network_id" {
  value       = unifi_network.iot_network.id
  description = "ID of IOT-SMART-HOME network"
}

output "homelab_client_reservations" {
  value = {
    intel-server      = "${unifi_client.intel_server.name} -> ${unifi_client.intel_server.fixed_ip}"
    garage-nas        = "${unifi_client.garage_nas.name} -> ${unifi_client.garage_nas.fixed_ip}"
    bazzite-gaming-pc = "${unifi_client.bazzite_gaming_pc.name} -> ${unifi_client.bazzite_gaming_pc.fixed_ip}"
    brother-printer   = "${unifi_client.brother_printer.name} -> ${unifi_client.brother_printer.fixed_ip}"
  }
  description = "Static DHCP reservations for active homelab clients on Default LAN"
}

output "local_dns_ingress" {
  value       = "${unifi_dns_record.ingress_target.name} -> ${unifi_dns_record.ingress_target.value}"
  description = "Local split-horizon DNS ingress target (Caddy on intel-server)"
}

output "wireguard_endpoint" {
  value       = "vpn.${var.public_domain}:${var.wireguard_port}"
  description = "Public DDNS endpoint for WireGuard client profiles"
}

output "wireguard_server_public_key" {
  value       = unifi_vpn_server.wireguard.wireguard.public_key
  description = "UDM-Pro WireGuard server public key (paste into client Peer PublicKey)"
}
