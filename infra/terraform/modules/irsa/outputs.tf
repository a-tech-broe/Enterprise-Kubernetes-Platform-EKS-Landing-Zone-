output "role_arn" {
  description = "ARN for the eks.amazonaws.com/role-arn service account annotation."
  value       = aws_iam_role.this.arn

  depends_on = [aws_iam_role_policy.this, aws_iam_role_policy_attachment.this]
}
