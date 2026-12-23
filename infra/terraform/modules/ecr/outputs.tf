output "repository_urls" {
  description = "Repository URLs, keyed by name."
  value       = { for name, repo in aws_ecr_repository.this : name => repo.repository_url }
}

output "repository_arns" {
  description = "Repository ARNs."
  value       = [for repo in aws_ecr_repository.this : repo.arn]
}
