variable "name" {
  description = "IAM role name."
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

variable "service_accounts" {
  description = "Service accounts allowed to assume the role, as namespace:name."
  type        = list(string)
}

variable "inline_policies" {
  description = "Inline policy JSON documents, keyed by policy name."
  type        = map(string)
  default     = {}
}

variable "managed_policy_arns" {
  description = "Managed policies to attach, keyed by a static label."
  type        = map(string)
  default     = {}
}
