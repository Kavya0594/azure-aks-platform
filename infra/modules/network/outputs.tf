output "aks_subnet_id" {
  value       = azurerm_subnet.aks.id
  description = "Subnet ID for AKS node pools."
}

output "vnet_id" {
  value       = azurerm_virtual_network.this.id
  description = "Virtual network ID."
}
