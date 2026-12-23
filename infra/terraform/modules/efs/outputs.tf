output "file_system_id" {
  description = "File system ID for the EFS StorageClass."
  value       = aws_efs_file_system.this.id
}
