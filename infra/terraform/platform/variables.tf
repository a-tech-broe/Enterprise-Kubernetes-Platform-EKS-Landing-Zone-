variable "project" {
  description = "Project name, used as the prefix of every resource name."
  type        = string
  default     = "eks-platform"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,18}[a-z0-9]$", var.project))
    error_message = "project must be 3-20 lowercase letters, digits or hyphens."
  }
}

variable "environment" {
  description = "Environment name."
  type        = string

  validation {
    condition     = contains(["dev", "qa", "uat", "prod"], var.environment)
    error_message = "environment must be dev, qa, uat or prod."
  }
}

variable "region" {
  description = "AWS region."
  type        = string
}

variable "domain_name" {
  description = "Hosted zone created for this environment, such as dev.platform.example.com."
  type        = string
}

variable "kubernetes_version" {
  description = "EKS Kubernetes minor version."
  type        = string
  default     = "1.36"
}

# ---------------------------------------------------------------- network

variable "vpc_cidr" {
  description = "VPC CIDR, a /16 that does not overlap other environments."
  type        = string
}

variable "az_count" {
  description = "Availability zones to span."
  type        = number
  default     = 3
}

variable "single_nat_gateway" {
  description = "Share one NAT gateway to save cost. Use false for production."
  type        = bool
  default     = true
}

variable "enable_interface_endpoints" {
  description = "Keep AWS API traffic off the NAT gateways. Adds an hourly cost per endpoint and AZ."
  type        = bool
  default     = false
}

# ---------------------------------------------------------------- compute

variable "system_node_group" {
  description = "Managed node group for cluster-critical controllers. arm64 instance types only."
  type = object({
    instance_types = list(string)
    min_size       = number
    max_size       = number
  })
  default = {
    instance_types = ["t4g.large"]
    min_size       = 2
    max_size       = 4
  }
}

variable "karpenter_capacity_types" {
  description = "Capacity types Karpenter may launch."
  type        = list(string)
  default     = ["spot", "on-demand"]

  validation {
    condition     = length(setsubtract(var.karpenter_capacity_types, ["spot", "on-demand"])) == 0
    error_message = "Allowed values are spot and on-demand."
  }
}

variable "karpenter_cpu_limit" {
  description = "Total vCPUs Karpenter may provision, as a cost guardrail."
  type        = number
  default     = 64
}

variable "management_instance_type" {
  description = "Management host instance type. arm64 only."
  type        = string
  default     = "t4g.medium"
}

# ---------------------------------------------------------------- operations

variable "cluster_admin_arns" {
  description = "IAM role or user ARNs granted cluster admin, keyed by a label."
  type        = map(string)
  default     = {}
}

variable "log_retention_days" {
  description = "CloudWatch retention for control plane and flow logs."
  type        = number
  default     = 30
}

variable "telemetry_retention_days" {
  description = "Loki and Tempo retention."
  type        = number
  default     = 14
}

variable "alarm_emails" {
  description = "Email addresses for CloudWatch alarms. Each must confirm its subscription."
  type        = set(string)
  default     = []
}

variable "protect_from_deletion" {
  description = "Enable EKS deletion protection and refuse to delete non-empty buckets and zones."
  type        = bool
  default     = false
}
