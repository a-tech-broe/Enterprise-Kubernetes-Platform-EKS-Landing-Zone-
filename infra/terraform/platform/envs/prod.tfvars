environment = "prod"
region      = "us-east-1"
domain_name = "prod.platform.example.com"
vpc_cidr    = "10.40.0.0/16"

single_nat_gateway         = false
enable_interface_endpoints = true
protect_from_deletion      = true
log_retention_days         = 365
telemetry_retention_days   = 30
karpenter_cpu_limit        = 256

system_node_group = {
  instance_types = ["m7g.large"]
  min_size       = 3
  max_size       = 6
}
