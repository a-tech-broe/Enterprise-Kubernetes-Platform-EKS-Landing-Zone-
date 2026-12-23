output "vpc_id" {
  description = "VPC ID."
  value       = aws_vpc.this.id
}

output "private_subnet_ids" {
  description = "Private subnet IDs, for nodes and internal services."
  value       = [for s in aws_subnet.private : s.id]

  # Nodes need working egress before they can join the cluster.
  depends_on = [aws_route.private_nat, aws_route_table_association.private]
}

output "intra_subnet_ids" {
  description = "Isolated subnet IDs, for EKS control plane interfaces."
  value       = [for s in aws_subnet.intra : s.id]
}
