variable "cluster_name" {
  description = "EKS cluster name."
  type        = string
}

variable "vpc_id" {
  description = "VPC ID."
  type        = string
}

variable "subnet_id" {
  description = "Private subnet for the host."
  type        = string
}

variable "cluster_security_group_id" {
  description = "Cluster security group, opened to the host on 443."
  type        = string
}

variable "kms_key_arn" {
  description = "Key for the root volume."
  type        = string
}

variable "instance_type" {
  description = "Instance type. Must be arm64."
  type        = string
}
