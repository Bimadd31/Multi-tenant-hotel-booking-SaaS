variable "project" {
  type    = string
  default = "hotel-saas"
}

variable "region" {
  type    = string
  default = "eu-west-1"
}

variable "cluster_name" {
  type = string
}

variable "cluster_endpoint" {
  type = string
}

variable "cluster_ca" {
  type = string
}

variable "ecr_registry" {
  description = "ECR registry URL"
  type        = string
}

variable "image_tag" {
  type    = string
  default = "latest"
}

variable "rds_endpoint" {
  type = string
}

variable "rds_password" {
  type      = string
  sensitive = true
}

variable "invoices_bucket_name" {
  description = "S3 bucket name for invoices (from base module output)"
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnets for Lambda VPC config"
  type        = list(string)
}

variable "node_sg_id" {
  description = "EKS node SG — Lambda security group will allow outbound to it"
  type        = string
}

variable "vpc_id" {
  type = string
}

variable "oidc_provider_arn" {
  description = "OIDC provider ARN for IRSA"
  type        = string
}

variable "oidc_provider_url" {
  description = "OIDC provider URL without https://"
  type        = string
}

variable "lambda_jar_s3_bucket" {
  description = "S3 bucket holding the Lambda shadow JARs"
  type        = string
}

variable "lambda_jar_s3_key_prefix" {
  description = "S3 key prefix for Lambda JARs (e.g. 'lambda-jars/v1.2.3')"
  type        = string
  default     = "lambda-jars/latest"
}

variable "jwt_secret" {
  description = "HS256 secret used by the API gateway to verify JWTs"
  type        = string
  sensitive   = true
}

variable "tenant_service_cluster_ip" {
  description = "ClusterIP of tenant-service for Lambda cross-boundary calls"
  type        = string
}
