# IAM for in-cluster controllers. Ansible installs the matching Helm releases.

data "aws_iam_policy_document" "cluster_autoscaler" {
  statement {
    sid = "Discover"
    actions = [
      "autoscaling:DescribeAutoScalingGroups",
      "autoscaling:DescribeAutoScalingInstances",
      "autoscaling:DescribeLaunchConfigurations",
      "autoscaling:DescribeScalingActivities",
      "autoscaling:DescribeTags",
      "ec2:DescribeImages",
      "ec2:DescribeInstanceTypes",
      "ec2:DescribeLaunchTemplateVersions",
      "ec2:GetInstanceTypesFromInstanceRequirements",
    ]
    resources = ["*"]
  }

  statement {
    sid       = "DescribeNodegroups"
    actions   = ["eks:DescribeNodegroup"]
    resources = ["arn:aws:eks:${data.aws_region.current.region}:*:nodegroup/${local.name}/*"]
  }

  statement {
    sid = "ScaleOwnGroups"
    actions = [
      "autoscaling:SetDesiredCapacity",
      "autoscaling:TerminateInstanceInAutoScalingGroup",
    ]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/k8s.io/cluster-autoscaler/${local.name}"
      values   = ["owned"]
    }
  }
}

data "aws_iam_policy_document" "external_dns" {
  statement {
    actions   = ["route53:ChangeResourceRecordSets", "route53:ListResourceRecordSets", "route53:ListTagsForResources"]
    resources = [module.dns.zone_arn]
  }

  statement {
    actions   = ["route53:ListHostedZones"]
    resources = ["*"]
  }
}

# Solves ACME DNS-01 challenges in the environment's zone.
data "aws_iam_policy_document" "cert_manager" {
  statement {
    actions   = ["route53:GetChange"]
    resources = ["arn:aws:route53:::change/*"]
  }

  statement {
    actions   = ["route53:ChangeResourceRecordSets", "route53:ListResourceRecordSets"]
    resources = [module.dns.zone_arn]
  }
}

locals {
  controllers = {
    alb-controller = {
      service_account = "kube-system:aws-load-balancer-controller"
      # Upstream policy, copied verbatim. Refresh it when upgrading the chart.
      policy = file("${path.module}/alb-controller-policy.json")
    }
    cluster-autoscaler = {
      service_account = "kube-system:cluster-autoscaler"
      policy          = data.aws_iam_policy_document.cluster_autoscaler.json
    }
    external-dns = {
      service_account = "external-dns:external-dns"
      policy          = data.aws_iam_policy_document.external_dns.json
    }
    cert-manager = {
      service_account = "cert-manager:cert-manager"
      policy          = data.aws_iam_policy_document.cert_manager.json
    }
  }
}

module "controller_irsa" {
  source   = "../modules/irsa"
  for_each = local.controllers

  name              = "${local.name}-${each.key}"
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_issuer       = module.eks.oidc_issuer
  service_accounts  = [each.value.service_account]
  inline_policies   = { controller = each.value.policy }
}
