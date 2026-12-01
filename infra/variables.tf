variable "project" {
  description = "Lowercase project identifier used in Azure resource names."
  type        = string
  default     = "kavya-platform"
  validation {
    condition     = can(regex("^[a-z0-9-]{3,18}$", var.project))
    error_message = "project must be 3-18 lowercase letters, digits, or hyphens."
  }
}

variable "environment" {
  description = "Deployment environment suffix."
  type        = string
  default     = "dev"
  validation {
    condition     = contains(["dev", "qa", "prod"], var.environment)
    error_message = "environment must be dev, qa, or prod."
  }
}

variable "location" {
  description = "Azure region."
  type        = string
  default     = "eastus2"
}

variable "name_suffix" {
  description = "Globally unique 3-6 character suffix for Azure Container Registry and Key Vault names."
  type        = string
  default     = "demo84"
  validation {
    condition     = can(regex("^[a-z0-9]{3,6}$", var.name_suffix))
    error_message = "name_suffix must be 3-6 lowercase letters or digits."
  }
}

variable "kubernetes_version" {
  description = "AKS Kubernetes version; null lets Azure select its supported default."
  type        = string
  default     = null
  nullable    = true
}

variable "vnet_address_space" {
  type        = list(string)
  description = "Virtual network CIDR blocks."
  default     = ["10.40.0.0/16"]
}

variable "aks_subnet_prefix" {
  type        = string
  description = "Subnet dedicated to AKS nodes."
  default     = "10.40.1.0/24"
}

variable "private_cluster_enabled" {
  type        = bool
  description = "Create a private AKS API server. Set true for production and provide private network access."
  default     = false
}

variable "system_vm_size" {
  type        = string
  default     = "Standard_D2s_v5"
}

variable "system_node_count" {
  type        = number
  default     = 1
}

variable "system_min_count" {
  type        = number
  default     = 1
}

variable "system_max_count" {
  type        = number
  default     = 3
}

variable "user_vm_size" {
  type        = string
  default     = "Standard_D2s_v5"
}

variable "user_min_count" {
  type        = number
  default     = 1
}

variable "user_max_count" {
  type        = number
  default     = 4
}

variable "tags" {
  type        = map(string)
  description = "Additional resource tags."
  default = {
    owner       = "platform-engineering"
    cost_center = "engineering-lab"
  }
}
