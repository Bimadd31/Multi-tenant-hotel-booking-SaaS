variable "project" {
  type    = string
  default = "hotel-saas"
}

variable "region" {
  type    = string
  default = "eu-north-1"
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
  description = "ECR registry URL (account_id.dkr.ecr.region.amazonaws.com)"
  type        = string
}

variable "image_tag" {
  description = "Docker image tag deployed (e.g. git SHA)"
  type        = string
  default     = "latest"
}

variable "rds_endpoint" {
  type = string
}

variable "rds_password" {
  type      = string
  sensitive = true
}
