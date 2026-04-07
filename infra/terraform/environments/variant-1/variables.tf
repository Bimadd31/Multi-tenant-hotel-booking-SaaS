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
