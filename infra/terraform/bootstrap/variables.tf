variable "project" {
  description = "Project name. Must match the platform root module."
  type        = string
  default     = "eks-platform"
}

variable "region" {
  description = "Region for the state bucket, lock table and registry."
  type        = string
  default     = "us-east-1"
}

variable "github_repository" {
  description = "Repository allowed to deploy, as owner/name."
  type        = string

  validation {
    condition     = can(regex("^[^/]+/[^/]+$", var.github_repository))
    error_message = "github_repository must look like owner/name."
  }
}

variable "github_subject_prefix" {
  description = "Override for the start of the OIDC sub claim, for repositories that use a customised or ID-based subject format."
  type        = string
  default     = null
}

variable "environments" {
  description = "Environments hosted in this AWS account."
  type        = set(string)
  default     = ["dev", "qa", "uat", "prod"]
}

variable "applications" {
  description = "Applications that need an image repository. Match the directory names under apps/."
  type        = set(string)
  default     = ["sample-app"]
}
