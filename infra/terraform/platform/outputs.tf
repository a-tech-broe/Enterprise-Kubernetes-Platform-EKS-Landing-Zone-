# Read by Ansible through `terraform output -json`. Contains no secrets.
output "platform" {
  description = "Everything Ansible needs to configure the cluster."
  value = {
    environment        = var.environment
    region             = var.region
    cluster_name       = module.eks.cluster_name
    cluster_endpoint   = module.eks.cluster_endpoint
    kubernetes_version = var.kubernetes_version
    vpc_id             = module.network.vpc_id
    vpc_cidr           = var.vpc_cidr
    domain_name        = var.domain_name
    zone_id            = module.dns.zone_id
    efs_id             = module.efs.file_system_id
    kms_key_arn        = module.kms.key_arn
    transfer_bucket    = module.management.transfer_bucket
    telemetry_days     = var.telemetry_retention_days
    telemetry_buckets  = module.observability.buckets

    karpenter = {
      node_role = module.karpenter.node_role_name
      queue     = module.karpenter.queue_name
      cpu_limit = var.karpenter_cpu_limit
      capacity  = var.karpenter_capacity_types
    }

    role_arns = merge(
      { for name, m in module.controller_irsa : name => m.role_arn },
      module.observability.role_arns,
      { karpenter = module.karpenter.controller_role_arn },
    )
  }
}

output "name_servers" {
  description = "Create an NS record for domain_name with these values in the parent zone."
  value       = module.dns.name_servers
}

output "management_instance_id" {
  description = "Connect with: aws ssm start-session --target <id>"
  value       = module.management.instance_id
}
