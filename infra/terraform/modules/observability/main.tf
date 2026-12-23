data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# ---------------------------------------------------------------- Loki and Tempo storage

resource "aws_s3_bucket" "telemetry" {
  # Checkov cannot follow for_each references, so it misses the next three.
  #checkov:skip=CKV_AWS_145:Encrypted with the platform key below
  #checkov:skip=CKV2_AWS_6:Public access is blocked below
  #checkov:skip=CKV2_AWS_61:Lifecycle rules are set below
  #checkov:skip=CKV_AWS_144:Telemetry is reproducible and expires; replication is not worth the cost
  #checkov:skip=CKV_AWS_18:Written only by in-cluster collectors through IRSA
  #checkov:skip=CKV_AWS_21:Loki and Tempo manage object lifetimes; versions would defeat retention
  #checkov:skip=CKV2_AWS_62:No consumers need event notifications
  for_each = toset(["loki", "tempo"])

  bucket        = "${var.cluster_name}-${each.key}-${data.aws_caller_identity.current.account_id}"
  force_destroy = var.force_destroy
}

resource "aws_s3_bucket_public_access_block" "telemetry" {
  for_each = aws_s3_bucket.telemetry

  bucket                  = each.value.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "telemetry" {
  for_each = aws_s3_bucket.telemetry

  bucket = each.value.id

  rule {
    bucket_key_enabled = true

    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
  }
}

# A backstop: Loki and Tempo delete expired data themselves.
resource "aws_s3_bucket_lifecycle_configuration" "telemetry" {
  for_each = aws_s3_bucket.telemetry

  bucket = each.value.id

  rule {
    id     = "expire"
    status = "Enabled"
    filter {}

    expiration {
      days = var.telemetry_retention_days + 7
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

data "aws_iam_policy_document" "telemetry" {
  for_each = aws_s3_bucket.telemetry

  statement {
    actions   = ["s3:ListBucket"]
    resources = [each.value.arn]
  }

  statement {
    actions   = ["s3:DeleteObject", "s3:GetObject", "s3:PutObject"]
    resources = ["${each.value.arn}/*"]
  }

  statement {
    actions   = ["kms:Decrypt", "kms:GenerateDataKey"]
    resources = [var.kms_key_arn]
  }
}

module "telemetry_irsa" {
  source   = "../irsa"
  for_each = toset(["loki", "tempo"])

  name              = "${var.cluster_name}-${each.key}"
  oidc_provider_arn = var.oidc_provider_arn
  oidc_issuer       = var.oidc_issuer
  service_accounts  = ["monitoring:${each.key}"]
  inline_policies   = { s3 = data.aws_iam_policy_document.telemetry[each.key].json }
}

# ---------------------------------------------------------------- CloudWatch

resource "aws_sns_topic" "alarms" {
  name              = "${var.cluster_name}-alarms"
  kms_master_key_id = var.kms_key_arn
}

resource "aws_sns_topic_subscription" "email" {
  for_each = var.alarm_emails

  topic_arn = aws_sns_topic.alarms.arn
  protocol  = "email"
  endpoint  = each.value
}

locals {
  alarms = {
    failed-nodes = {
      metric    = "cluster_failed_node_count"
      threshold = 0
      periods   = 5
      summary   = "One or more nodes are unhealthy"
    }
    node-cpu = {
      metric    = "node_cpu_utilization"
      threshold = 85
      periods   = 15
      summary   = "Average node CPU above 85%"
    }
    node-memory = {
      metric    = "node_memory_utilization"
      threshold = 85
      periods   = 15
      summary   = "Average node memory above 85%"
    }
    node-disk = {
      metric    = "node_filesystem_utilization"
      threshold = 80
      periods   = 15
      summary   = "Average node disk usage above 80%"
    }
  }

  widgets = [
    { title = "Node count", metrics = ["cluster_node_count", "cluster_failed_node_count"] },
    { title = "Node CPU %", metrics = ["node_cpu_utilization", "node_cpu_reserved_capacity"] },
    { title = "Node memory %", metrics = ["node_memory_utilization", "node_memory_reserved_capacity"] },
    { title = "Node disk %", metrics = ["node_filesystem_utilization"] },
    { title = "Pod CPU and memory %", metrics = ["pod_cpu_utilization", "pod_memory_utilization"] },
    { title = "Container restarts", metrics = ["pod_number_of_container_restarts"] },
  ]
}

resource "aws_cloudwatch_metric_alarm" "this" {
  for_each = local.alarms

  alarm_name          = "${var.cluster_name}-${each.key}"
  alarm_description   = each.value.summary
  namespace           = "ContainerInsights"
  metric_name         = each.value.metric
  dimensions          = { ClusterName = var.cluster_name }
  statistic           = "Average"
  comparison_operator = "GreaterThanThreshold"
  threshold           = each.value.threshold
  period              = 60
  evaluation_periods  = each.value.periods
  treat_missing_data  = "missing"
  alarm_actions       = [aws_sns_topic.alarms.arn]
  ok_actions          = [aws_sns_topic.alarms.arn]
}

resource "aws_cloudwatch_dashboard" "this" {
  dashboard_name = var.cluster_name

  dashboard_body = jsonencode({
    widgets = concat(
      [for i, w in local.widgets : {
        type   = "metric"
        x      = (i % 3) * 8
        y      = floor(i / 3) * 6
        width  = 8
        height = 6
        properties = {
          title   = w.title
          region  = data.aws_region.current.region
          period  = 60
          stat    = "Average"
          view    = "timeSeries"
          metrics = [for m in w.metrics : ["ContainerInsights", m, "ClusterName", var.cluster_name]]
        }
      }],
      [{
        type   = "log"
        x      = 0
        y      = 12
        width  = 24
        height = 6
        properties = {
          title  = "Denied Kubernetes API requests"
          region = data.aws_region.current.region
          view   = "table"
          query  = "SOURCE '/aws/eks/${var.cluster_name}/cluster' | fields @timestamp, user.username, verb, objectRef.resource, objectRef.namespace | filter @logStream like /kube-apiserver-audit/ and responseStatus.code = 403 | sort @timestamp desc | limit 50"
        }
      }],
    )
  })
}
