variable "name" {
  type = string
}
variable "location" {
  type = string
}
variable "resource_group_name" {
  type = string
}
variable "dns_prefix" {
  type = string
}
variable "kubernetes_version" {
  type    = string
  default = null
}
variable "aks_subnet_id" {
  type = string
}
variable "log_analytics_workspace_id" {
  type = string
}
variable "private_cluster_enabled" {
  type = bool
}
variable "system_vm_size" {
  type = string
}
variable "system_node_count" {
  type = number
}
variable "system_min_count" {
  type = number
}
variable "system_max_count" {
  type = number
}
variable "user_vm_size" {
  type = string
}
variable "user_min_count" {
  type = number
}
variable "user_max_count" {
  type = number
}
variable "tags" {
  type = map(string)
}
