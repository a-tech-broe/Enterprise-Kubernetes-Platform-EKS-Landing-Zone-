output "key_arn" {
  description = "ARN of the platform key."
  value       = aws_kms_key.this.arn

  # Consumers must not use the key before the alias and policy are in place.
  depends_on = [aws_kms_alias.this]
}
