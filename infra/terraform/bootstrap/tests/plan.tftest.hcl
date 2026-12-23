mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}" }
  }
  mock_data "aws_caller_identity" {
    defaults = { account_id = "111122223333" }
  }
}

variables {
  github_repository = "owner/repo"
}

run "one_deploy_role_per_environment" {
  command = plan

  assert {
    condition     = length(aws_iam_role.github) == 6
    error_message = "Expected the plan and app roles plus one deploy role for each of four environments."
  }
}
