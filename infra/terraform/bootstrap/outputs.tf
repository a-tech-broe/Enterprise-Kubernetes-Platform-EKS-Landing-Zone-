output "github_variables" {
  description = "Set each of these as a GitHub Actions repository variable."
  value = {
    AWS_ACCOUNT_ID  = local.account_id
    AWS_REGION      = var.region
    PROJECT         = var.project
    TF_STATE_BUCKET = aws_s3_bucket.state.id
    TF_LOCK_TABLE   = aws_dynamodb_table.lock.name
  }
}

output "repository_urls" {
  description = "Image repositories, used in deploy/<app>/values.yaml."
  value       = module.ecr.repository_urls
}
