output "resource_group_name" {
  value       = azurerm_resource_group.platform.name
  description = "Resource group hosting the platform."
}

output "aks_cluster_name" {
  value       = module.aks.name
  description = "AKS cluster name."
}

output "aks_fqdn" {
  value       = module.aks.fqdn
  description = "AKS API endpoint FQDN."
}

output "container_registry_name" {
  value       = azurerm_container_registry.platform.name
  description = "ACR registry name."
}

output "key_vault_name" {
  value       = azurerm_key_vault.platform.name
  description = "Key Vault name."
}

output "platform_api_identity_client_id" {
  value       = azurerm_user_assigned_identity.platform_api.client_id
  description = "Client ID to annotate on the Kubernetes service account."
}

output "oidc_issuer_url" {
  value       = module.aks.oidc_issuer_url
  description = "AKS OIDC issuer URL used by workload identity federation."
}
