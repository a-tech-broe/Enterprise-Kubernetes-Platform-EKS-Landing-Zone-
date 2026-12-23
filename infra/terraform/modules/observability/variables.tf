variable "cluster_name" {
  description = "EKS cluster name."
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN of the cluster's IAM OIDC provider."
  type        = string
}

variable "oidc_issuer" {
  description = "Cluster OIDC issuer, without the https:// prefix."
  type        = string
}

variable "kms_key_arn" {
  description = "Encryption key."
  type        = string
}

variable "telemetry_retention_days" {
  description = "How long Loki and Tempo keep data."
  type        = number
}

variable "alarm_emails" {
  description = "Email addresses subscribed to CloudWatch alarms."
  type        = set(string)
}

variable "force_destroy" {
  description = "Allow Terraform to delete buckets that still hold telemetry."
  type        = bool
}
