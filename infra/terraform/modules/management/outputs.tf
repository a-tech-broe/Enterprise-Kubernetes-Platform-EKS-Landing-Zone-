output "instance_id" {
  description = "Management host instance ID."
  value       = aws_instance.this.id
}

output "role_arn" {
  description = "Management host IAM role ARN."
  value       = aws_iam_role.this.arn
}

output "transfer_bucket" {
  description = "Bucket used by the Ansible SSM connection."
  value       = aws_s3_bucket.transfer.id
}

output "verify_rollout_document" {
  description = "SSM document the app pipeline uses to verify a rollout."
  value       = aws_ssm_document.verify_rollout.name
}
