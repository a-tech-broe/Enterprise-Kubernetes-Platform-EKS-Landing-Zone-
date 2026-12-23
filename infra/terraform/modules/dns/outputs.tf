output "zone_id" {
  description = "Hosted zone ID."
  value       = aws_route53_zone.this.zone_id
}

output "zone_arn" {
  description = "Hosted zone ARN."
  value       = aws_route53_zone.this.arn
}

output "name_servers" {
  description = "Name servers to delegate to from the parent zone."
  value       = aws_route53_zone.this.name_servers
}
