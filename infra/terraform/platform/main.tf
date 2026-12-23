data "aws_region" "current" {}

locals {
  name = "${var.project}-${var.environment}"

  tags = {
    Project     = var.project
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

module "kms" {
  source = "../modules/kms"

  name = local.name
}

module "network" {
  source = "../modules/network"

  name                       = local.name
  cidr                       = var.vpc_cidr
  az_count                   = var.az_count
  single_nat_gateway         = var.single_nat_gateway
  enable_interface_endpoints = var.enable_interface_endpoints
  log_retention_days         = var.log_retention_days
  kms_key_arn                = module.kms.key_arn
}

module "eks" {
  source = "../modules/eks"

  name                     = local.name
  kubernetes_version       = var.kubernetes_version
  control_plane_subnet_ids = module.network.intra_subnet_ids
  node_subnet_ids          = module.network.private_subnet_ids
  kms_key_arn              = module.kms.key_arn
  system_node_group        = var.system_node_group
  deletion_protection      = var.protect_from_deletion
  log_retention_days       = var.log_retention_days
  admin_principal_arns     = var.cluster_admin_arns
  tags                     = local.tags
}

module "karpenter" {
  source = "../modules/karpenter"

  cluster_name      = module.eks.cluster_name
  cluster_arn       = module.eks.cluster_arn
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_issuer       = module.eks.oidc_issuer
}

module "efs" {
  source = "../modules/efs"

  name                     = local.name
  vpc_id                   = module.network.vpc_id
  subnet_ids               = module.network.private_subnet_ids
  subnet_count             = var.az_count
  client_security_group_id = module.eks.cluster_security_group_id
  kms_key_arn              = module.kms.key_arn
}

module "dns" {
  source = "../modules/dns"

  domain_name   = var.domain_name
  force_destroy = !var.protect_from_deletion
}

module "observability" {
  source = "../modules/observability"

  cluster_name             = module.eks.cluster_name
  oidc_provider_arn        = module.eks.oidc_provider_arn
  oidc_issuer              = module.eks.oidc_issuer
  kms_key_arn              = module.kms.key_arn
  telemetry_retention_days = var.telemetry_retention_days
  alarm_emails             = var.alarm_emails
  force_destroy            = !var.protect_from_deletion
}

module "management" {
  source = "../modules/management"

  cluster_name              = module.eks.cluster_name
  vpc_id                    = module.network.vpc_id
  subnet_id                 = module.network.private_subnet_ids[0]
  cluster_security_group_id = module.eks.cluster_security_group_id
  kms_key_arn               = module.kms.key_arn
  instance_type             = var.management_instance_type
}

# Declared here rather than passed to the EKS module, which would be circular.
resource "aws_eks_access_entry" "management" {
  cluster_name  = module.eks.cluster_name
  principal_arn = module.management.role_arn
}

resource "aws_eks_access_policy_association" "management" {
  cluster_name  = module.eks.cluster_name
  principal_arn = aws_eks_access_entry.management.principal_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }
}
