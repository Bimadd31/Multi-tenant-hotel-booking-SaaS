variable "project" {
  type    = string
  default = "hotel-saas"
}

variable "region" {
  type    = string
  default = "eu-north-1"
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

variable "rabbitmq_password" {
  type      = string
  sensitive = true
}

variable "grafana_admin_password" {
  type      = string
  sensitive = true
}

variable "jwt_secret" {
  type      = string
  sensitive = true
}
