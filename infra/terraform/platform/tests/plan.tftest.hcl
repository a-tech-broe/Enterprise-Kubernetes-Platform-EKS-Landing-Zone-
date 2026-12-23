# Plans the whole environment against mocked providers. Needs no AWS account.

mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = { names = ["us-east-1a", "us-east-1b", "us-east-1c"] }
  }
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}" }
  }
  mock_data "aws_caller_identity" {
    defaults = { account_id = "111122223333" }
  }
  mock_data "aws_partition" {
    defaults = { partition = "aws" }
  }
  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }
}

mock_provider "tls" {}

variables {
  environment = "dev"
  region      = "us-east-1"
  domain_name = "dev.platform.example.com"
  vpc_cidr    = "10.10.0.0/16"
}

run "defaults" {
  command = plan

  assert {
    condition     = output.platform.cluster_name == "eks-platform-dev"
    error_message = "The cluster name must be <project>-<environment>; IAM policies depend on it."
  }
}

run "production_settings" {
  command = plan

  variables {
    environment                = "prod"
    single_nat_gateway         = false
    enable_interface_endpoints = true
    protect_from_deletion      = true
    alarm_emails               = ["ops@example.com"]
    cluster_admin_arns         = { platform = "arn:aws:iam::111122223333:role/platform" }
  }
}

run "rejects_unknown_environment" {
  command = plan

  variables {
    environment = "staging"
  }

  expect_failures = [var.environment]
}
