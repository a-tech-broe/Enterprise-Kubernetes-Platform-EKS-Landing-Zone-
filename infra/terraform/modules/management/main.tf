data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}
data "aws_region" "current" {}

data "aws_ssm_parameter" "ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

# ---------------------------------------------------------------- identity

data "aws_iam_policy_document" "assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "this" {
  statement {
    sid       = "DiscoverCluster"
    actions   = ["eks:DescribeCluster"]
    resources = ["arn:${data.aws_partition.current.partition}:eks:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:cluster/${var.cluster_name}"]
  }
}

resource "aws_iam_role" "this" {
  name               = "${var.cluster_name}-management"
  assume_role_policy = data.aws_iam_policy_document.assume.json
}

resource "aws_iam_role_policy" "this" {
  name   = "platform-management"
  role   = aws_iam_role.this.id
  policy = data.aws_iam_policy_document.this.json
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.this.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "this" {
  name = "${var.cluster_name}-management"
  role = aws_iam_role.this.name
}

# ---------------------------------------------------------------- network

# No ingress rules: access is through SSM Session Manager only.
resource "aws_security_group" "this" {
  name_prefix = "${var.cluster_name}-management-"
  description = "Management host, no inbound access"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.cluster_name}-management" }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_vpc_security_group_egress_rule" "all" {
  #checkov:skip=CKV_AWS_382:Installs tools from public release hosts and reaches the cluster
  security_group_id = aws_security_group.this.id
  description       = "Outbound to AWS APIs, release hosts and the cluster"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_vpc_security_group_ingress_rule" "cluster_api" {
  security_group_id            = var.cluster_security_group_id
  description                  = "Kubernetes API from the management host"
  referenced_security_group_id = aws_security_group.this.id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
}

# ---------------------------------------------------------------- instance

resource "aws_instance" "this" {
  ami                    = data.aws_ssm_parameter.ami.insecure_value
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [aws_security_group.this.id]
  iam_instance_profile   = aws_iam_instance_profile.this.name
  ebs_optimized          = true
  monitoring             = true

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_size = 30
    volume_type = "gp3"
    encrypted   = true
    kms_key_id  = var.kms_key_arn
  }

  # The Ansible dynamic inventory selects hosts by these tags.
  tags = {
    Name = "${var.cluster_name}-management"
    Role = "management"
  }

  # New AMI releases should not replace the host on every apply. Taint it to
  # rebuild; Ansible restores everything on it.
  lifecycle {
    ignore_changes = [ami]
  }
}

# ---------------------------------------------------------------- Ansible over SSM

# The Ansible SSM connection plugin moves files through this bucket.
resource "aws_s3_bucket" "transfer" {
  #checkov:skip=CKV_AWS_144:Holds short-lived transfer files only
  #checkov:skip=CKV_AWS_145:SSE-S3 is sufficient for files that expire within a day
  #checkov:skip=CKV2_AWS_62:No consumers need event notifications
  #checkov:skip=CKV_AWS_18:Short-lived transfer files, access logs add no value
  #checkov:skip=CKV_AWS_21:Versioning would retain files that are meant to disappear
  bucket        = "${var.cluster_name}-ansible-${data.aws_caller_identity.current.account_id}"
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "transfer" {
  bucket                  = aws_s3_bucket.transfer.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "transfer" {
  bucket = aws_s3_bucket.transfer.id

  rule {
    id     = "expire"
    status = "Enabled"
    filter {}

    expiration {
      days = 1
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }
}

# ---------------------------------------------------------------- rollout checks

# The app pipeline may run only this document, not arbitrary shell commands.
# Parameters are restricted by pattern because they end up in a shell command.
resource "aws_ssm_document" "verify_rollout" {
  name            = "${var.cluster_name}-verify-rollout"
  document_type   = "Command"
  document_format = "JSON"

  content = jsonencode({
    schemaVersion = "2.2"
    description   = "Wait for an application rollout and smoke test it"
    parameters = {
      app = {
        type           = "String"
        description    = "Application name"
        allowedPattern = "^[a-z0-9]([a-z0-9-]{0,40}[a-z0-9])?$"
      }
      tag = {
        type           = "String"
        description    = "Expected image tag"
        allowedPattern = "^[a-zA-Z0-9][a-zA-Z0-9._-]{0,127}$"
      }
    }
    mainSteps = [{
      action = "aws:runShellScript"
      name   = "verify"
      inputs = {
        timeoutSeconds = "1500"
        runCommand     = ["/usr/local/bin/platform-verify-rollout '{{ app }}' '{{ tag }}'"]
      }
    }]
  })
}
