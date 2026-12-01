locals {
  name_prefix = "${var.project}-${var.environment}"
  common_tags = merge(var.tags, {
    environment = var.environment
    managed_by  = "terraform"
    project     = var.project
  })
}

resource "azurerm_resource_group" "platform" {
  name     = "rg-${local.name_prefix}"
  location = var.location
  tags     = local.common_tags
}

module "network" {
  source              = "./modules/network"
  name                = local.name_prefix
  location            = azurerm_resource_group.platform.location
  resource_group_name = azurerm_resource_group.platform.name
  address_space       = var.vnet_address_space
  aks_subnet_prefix   = var.aks_subnet_prefix
  tags                = local.common_tags
}

resource "azurerm_log_analytics_workspace" "platform" {
  name                = "law-${local.name_prefix}"
  location            = azurerm_resource_group.platform.location
  resource_group_name = azurerm_resource_group.platform.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.common_tags
}

resource "azurerm_container_registry" "platform" {
  name                = replace("acr${var.project}${var.environment}${var.name_suffix}", "-", "")
  resource_group_name = azurerm_resource_group.platform.name
  location            = azurerm_resource_group.platform.location
  sku                 = "Standard"
  admin_enabled       = false
  tags                = local.common_tags
}

resource "azurerm_key_vault" "platform" {
  name                       = "${substr("kv-${var.project}-${var.environment}", 0, 17)}-${var.name_suffix}"
  location                   = azurerm_resource_group.platform.location
  resource_group_name        = azurerm_resource_group.platform.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  enable_rbac_authorization  = true
  purge_protection_enabled   = true
  soft_delete_retention_days = 7
  public_network_access_enabled = true
  tags                       = local.common_tags
}

data "azurerm_client_config" "current" {}

module "aks" {
  source                     = "./modules/aks"
  name                       = "aks-${local.name_prefix}"
  location                   = azurerm_resource_group.platform.location
  resource_group_name        = azurerm_resource_group.platform.name
  dns_prefix                 = "${var.project}-${var.environment}"
  kubernetes_version         = var.kubernetes_version
  aks_subnet_id              = module.network.aks_subnet_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.platform.id
  private_cluster_enabled   = var.private_cluster_enabled
  system_vm_size             = var.system_vm_size
  system_node_count          = var.system_node_count
  system_min_count           = var.system_min_count
  system_max_count           = var.system_max_count
  user_vm_size               = var.user_vm_size
  user_min_count             = var.user_min_count
  user_max_count             = var.user_max_count
  tags                       = local.common_tags
}

resource "azurerm_role_assignment" "aks_acr_pull" {
  scope                = azurerm_container_registry.platform.id
  role_definition_name = "AcrPull"
  principal_id         = module.aks.kubelet_identity_object_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_user_assigned_identity" "platform_api" {
  name                = "id-${local.name_prefix}-platform-api"
  location            = azurerm_resource_group.platform.location
  resource_group_name = azurerm_resource_group.platform.name
  tags                = local.common_tags
}

resource "azurerm_role_assignment" "platform_api_keyvault_reader" {
  scope                = azurerm_key_vault.platform.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.platform_api.principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_federated_identity_credential" "platform_api" {
  name                = "fic-${local.name_prefix}-platform-api"
  resource_group_name = azurerm_resource_group.platform.name
  parent_id           = azurerm_user_assigned_identity.platform_api.id
  audience            = ["api://AzureADTokenExchange"]
  issuer              = module.aks.oidc_issuer_url
  subject             = "system:serviceaccount:platform:platform-api"
}
