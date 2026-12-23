variable "name" {
  description = "Name prefix, also used as the Karpenter discovery tag value."
  type        = string
}

variable "cidr" {
  description = "VPC CIDR block. Must be a /16; the subnet layout assumes it."
  type        = string

  validation {
    condition     = can(cidrhost(var.cidr, 0)) && endswith(var.cidr, "/16")
    error_message = "cidr must be a valid /16 IPv4 block."
  }
}

variable "az_count" {
  description = "Number of availability zones to span."
  type        = number
  default     = 3

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 6
    error_message = "az_count must be between 2 and 6."
  }
}

variable "single_nat_gateway" {
  description = "Use one shared NAT gateway instead of one per AZ. Cheaper, but an AZ outage can cut off egress."
  type        = bool
}

variable "enable_interface_endpoints" {
  description = "Create interface VPC endpoints for the AWS APIs that nodes use most."
  type        = bool
}

variable "log_retention_days" {
  description = "Flow log retention."
  type        = number
}

variable "kms_key_arn" {
  description = "Key used to encrypt flow logs."
  type        = string
}
