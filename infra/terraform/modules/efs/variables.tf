variable "name" {
  description = "Name prefix."
  type        = string
}

variable "vpc_id" {
  description = "VPC for the mount target security group."
  type        = string
}

variable "subnet_ids" {
  description = "Subnets for mount targets, one per AZ."
  type        = list(string)
}

variable "subnet_count" {
  description = "Number of subnets, known at plan time."
  type        = number
}

variable "client_security_group_id" {
  description = "Security group allowed to mount the file system."
  type        = string
}

variable "kms_key_arn" {
  description = "Encryption key."
  type        = string
}
