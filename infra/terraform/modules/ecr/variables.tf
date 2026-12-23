variable "repositories" {
  description = "Repository names to create."
  type        = set(string)
}

variable "max_images" {
  description = "Images kept per repository."
  type        = number
  default     = 100
}
