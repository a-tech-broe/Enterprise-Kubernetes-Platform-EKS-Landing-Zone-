# GitHub Actions signs in with OIDC, so no AWS keys are stored in GitHub.

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

locals {
  subject = coalesce(var.github_subject_prefix, "repo:${var.github_repository}")

  # Which workflow runs may assume each role.
  github_roles = merge(
    {
      plan = ["${local.subject}:pull_request", "${local.subject}:ref:refs/heads/main"]
      app  = concat(["${local.subject}:ref:refs/heads/main"], [for env in var.environments : "${local.subject}:environment:${env}"])
    },
    # Environment subjects are only issued after the environment's required
    # reviewers approve, which is what gates apply and destroy.
    { for env in var.environments : "deploy-${env}" => ["${local.subject}:environment:${env}"] },
  )
}

data "aws_iam_policy_document" "github_assume" {
  for_each = local.github_roles

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = each.value
    }
  }
}

resource "aws_iam_role" "github" {
  for_each = local.github_roles

  # The gha- prefix keeps these outside the pattern that deploy roles may edit.
  name                 = "gha-${var.project}-${each.key}"
  assume_role_policy   = data.aws_iam_policy_document.github_assume[each.key].json
  max_session_duration = 7200
}

# ---------------------------------------------------------------- plan: read only

resource "aws_iam_role_policy_attachment" "plan" {
  role       = aws_iam_role.github["plan"].name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

# ---------------------------------------------------------------- deploy: one role per environment

resource "aws_iam_role_policy_attachment" "deploy" {
  for_each = var.environments

  role       = aws_iam_role.github["deploy-${each.key}"].name
  policy_arn = "arn:aws:iam::aws:policy/PowerUserAccess"
}

data "aws_iam_policy_document" "deploy_iam" {
  #checkov:skip=CKV_AWS_356:Only read actions use "*"
  for_each = var.environments

  statement {
    sid = "ManageEnvironmentRoles"
    actions = [
      "iam:AddRoleToInstanceProfile",
      "iam:AttachRolePolicy",
      "iam:CreateInstanceProfile",
      "iam:CreatePolicy",
      "iam:CreatePolicyVersion",
      "iam:CreateRole",
      "iam:DeleteInstanceProfile",
      "iam:DeletePolicy",
      "iam:DeletePolicyVersion",
      "iam:DeleteRole",
      "iam:DeleteRolePolicy",
      "iam:DetachRolePolicy",
      "iam:PassRole",
      "iam:PutRolePolicy",
      "iam:RemoveRoleFromInstanceProfile",
      "iam:TagInstanceProfile",
      "iam:TagPolicy",
      "iam:TagRole",
      "iam:UntagInstanceProfile",
      "iam:UntagPolicy",
      "iam:UntagRole",
      "iam:UpdateAssumeRolePolicy",
      "iam:UpdateRole",
      "iam:UpdateRoleDescription",
    ]
    resources = [
      "arn:aws:iam::${local.account_id}:instance-profile/${var.project}-${each.key}-*",
      "arn:aws:iam::${local.account_id}:policy/${var.project}-${each.key}-*",
      "arn:aws:iam::${local.account_id}:role/${var.project}-${each.key}-*",
    ]
  }

  statement {
    sid = "ManageClusterOidcProviders"
    actions = [
      "iam:CreateOpenIDConnectProvider",
      "iam:DeleteOpenIDConnectProvider",
      "iam:TagOpenIDConnectProvider",
      "iam:UntagOpenIDConnectProvider",
      "iam:UpdateOpenIDConnectProviderThumbprint",
    ]
    resources = ["arn:aws:iam::${local.account_id}:oidc-provider/oidc.eks.*"]
  }

  statement {
    sid       = "ReadIam"
    actions   = ["iam:Get*", "iam:List*"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "deploy_iam" {
  for_each = var.environments

  name   = "environment-iam"
  role   = aws_iam_role.github["deploy-${each.key}"].id
  policy = data.aws_iam_policy_document.deploy_iam[each.key].json
}

# ---------------------------------------------------------------- app: push images, verify rollouts

data "aws_iam_policy_document" "app" {
  statement {
    sid       = "RegistryLogin"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid = "PushImages"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:DescribeImages",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart",
    ]
    resources = module.ecr.repository_arns
  }

  statement {
    sid       = "VerifyRolloutDocument"
    actions   = ["ssm:SendCommand"]
    resources = [for env in var.environments : "arn:aws:ssm:*:${local.account_id}:document/${var.project}-${env}-verify-rollout"]
  }

  statement {
    sid       = "VerifyRolloutTargets"
    actions   = ["ssm:SendCommand"]
    resources = ["arn:aws:ec2:*:${local.account_id}:instance/*"]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Role"
      values   = ["management"]
    }
  }

  statement {
    sid       = "VerifyRolloutResults"
    actions   = ["ec2:DescribeInstances", "ssm:GetCommandInvocation"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "app" {
  name   = "release-applications"
  role   = aws_iam_role.github["app"].id
  policy = data.aws_iam_policy_document.app.json
}
