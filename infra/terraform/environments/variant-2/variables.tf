variable "project" {
  type    = string
  default = "hotel-saas"
}

variable "region" {
  type    = string
  default = "eu-west-1"
}

variable "db_password" {
  type      = string
  sensitive = true
}

variable "ecr_registry" {
  description = "ECR registry URL (account_id.dkr.ecr.region.amazonaws.com)"
  type        = string
}

variable "image_tag" {
  type    = string
  default = "latest"
}

variable "lambda_jar_s3_bucket" {
  description = "S3 bucket holding the Lambda shadow JARs (separate from invoices bucket)"
  type        = string
}

variable "lambda_jar_s3_key_prefix" {
  description = "S3 key prefix for Lambda JARs — must match the IMAGE_TAG used by the build workflow (e.g. lambda-jars/abc1234)"
  type        = string
}

variable "grafana_admin_password" {
  type      = string
  sensitive = true
}

variable "jwt_secret" {
  type      = string
  sensitive = true
}

