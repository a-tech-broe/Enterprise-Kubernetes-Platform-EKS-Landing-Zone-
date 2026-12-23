output "controller_role_arn" {
  description = "IRSA role for the Karpenter controller."
  value       = module.controller_irsa.role_arn
}

output "node_role_name" {
  description = "IAM role name for nodes launched by Karpenter."
  value       = aws_iam_role.node.name
}

output "queue_name" {
  description = "Interruption queue name."
  value       = aws_sqs_queue.interruption.name
}
