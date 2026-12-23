variable "domain_name" {
  description = "Public hosted zone name for the environment."
  type        = string
}

variable "force_destroy" {
  description = "Delete leftover records when destroying the zone."
  type        = bool
}
