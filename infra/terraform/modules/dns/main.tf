resource "aws_route53_zone" "this" {
  #checkov:skip=CKV2_AWS_38:DNSSEC needs a DS record in the parent zone, which is outside this project
  #checkov:skip=CKV2_AWS_39:Public records only; query logging adds cost without a consumer
  name          = var.domain_name
  comment       = "Managed by Terraform; records are written by ExternalDNS"
  force_destroy = var.force_destroy
}
