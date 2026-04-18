variable "project" {
  description = "Project name prefix for all resource names"
  type        = string
  default     = "hotel-saas"
}

variable "region" {
  description = "AWS region"
  type        = string
  default     = "eu-north-1"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "private_subnet_cidrs" {
  description = "Three private subnet CIDRs (one per AZ)"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
}

variable "public_subnet_cidrs" {
  description = "Two public subnet CIDRs (for NAT gateway / load balancer)"
  type        = list(string)
  default     = ["10.0.101.0/24", "10.0.102.0/24"]
}

variable "availability_zones" {
  description = "AZs to spread subnets across"
  type        = list(string)
  default     = ["eu-north-1a", "eu-north-1b", "eu-north-1c"]
}

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t3.medium"
}

variable "db_name" {
  description = "Initial database name"
  type        = string
  default     = "hotel_registry"
}

variable "db_username" {
  description = "RDS master username"
  type        = string
  default     = "hotel"
  sensitive   = true
}

variable "db_password" {
  description = "RDS master password — override via tfvars / Secrets Manager"
  type        = string
  sensitive   = true
}

variable "variant" {
  description = "Deployment variant tag (v1 or v2)"
  type        = string
  validation {
    condition     = contains(["v1", "v2"], var.variant)
    error_message = "variant must be 'v1' or 'v2'."
  }
}

variable "grafana_admin_password" {
  description = "Grafana admin password for kube-prometheus-stack"
  type        = string
  sensitive   = true
}
