output "buckets" {
  description = "Telemetry bucket names, keyed by component."
  value       = { for k, b in aws_s3_bucket.telemetry : k => b.id }
}

output "role_arns" {
  description = "IRSA role ARNs, keyed by component."
  value       = { for k, m in module.telemetry_irsa : k => m.role_arn }
}
