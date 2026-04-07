output "vpc_id" {
  description = "VPC ID"
  value       = aws_vpc.main.id
}

output "private_subnet_ids" {
  description = "List of private subnet IDs"
  value       = aws_subnet.private[*].id
}

output "public_subnet_ids" {
  description = "List of public subnet IDs"
  value       = aws_subnet.public[*].id
}

output "rds_endpoint" {
  description = "RDS instance endpoint (host:port)"
  value       = aws_db_instance.postgres.endpoint
}

output "rds_address" {
  description = "RDS hostname only"
  value       = aws_db_instance.postgres.address
}

output "rds_sg_id" {
  description = "RDS security group ID (referenced by EKS node SG rule)"
  value       = aws_security_group.rds.id
}

output "invoices_bucket_name" {
  description = "S3 bucket name for invoices"
  value       = aws_s3_bucket.invoices.id
}

output "invoices_bucket_arn" {
  description = "S3 bucket ARN for invoices"
  value       = aws_s3_bucket.invoices.arn
}
