variable "name" {
  description = "Cluster name."
  type        = string
}

variable "kubernetes_version" {
  description = "EKS Kubernetes minor version."
  type        = string
}

variable "control_plane_subnet_ids" {
  description = "Subnets for the control plane network interfaces."
  type        = list(string)
}

variable "node_subnet_ids" {
  description = "Subnets for worker nodes."
  type        = list(string)
}

variable "kms_key_arn" {
  description = "Key for Kubernetes secrets, node volumes and control plane logs."
  type        = string
}

variable "admin_principal_arns" {
  description = "IAM principals granted cluster admin, keyed by a static label."
  type        = map(string)
}

variable "system_node_group" {
  description = "Sizing of the managed node group for cluster-critical controllers. Instance types must be arm64."
  type = object({
    instance_types = list(string)
    min_size       = number
    max_size       = number
  })
}

variable "node_disk_size" {
  description = "Root volume size for system nodes, in GiB."
  type        = number
  default     = 50
}

variable "deletion_protection" {
  description = "Block cluster deletion until this is turned off."
  type        = bool
}

variable "log_retention_days" {
  description = "Control plane log retention."
  type        = number
}

variable "tags" {
  description = "Tags for instances and volumes, which provider default_tags do not reach."
  type        = map(string)
}
