variable "project" {
  type    = string
  default = "hotel-saas"
}

variable "variant" {
  type = string
  validation {
    condition     = contains(["v1", "v2"], var.variant)
    error_message = "variant must be 'v1' or 'v2'."
  }
}

variable "region" {
  type    = string
  default = "eu-west-1"
}

variable "vpc_id" {
  description = "VPC to deploy the cluster into"
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnets for worker nodes and control plane ENIs"
  type        = list(string)
}

variable "rds_sg_id" {
  description = "RDS security group — add ingress rule so nodes can reach DB"
  type        = string
}

variable "node_instance_type" {
  description = "EC2 instance types for managed node group"
  type        = list(string)
  default     = ["t3.medium", "t3.large", "t3.xlarge"]
}

variable "node_desired_size" {
  type    = number
  default = 2
}

variable "node_min_size" {
  type    = number
  default = 2
}

variable "node_max_size" {
  type    = number
  default = 4
}

variable "kubernetes_version" {
  type    = string
  default = "1.32"
}

variable "admin_iam_arns" {
  description = "IAM principal ARNs to grant EKS cluster-admin access via access entries"
  type        = list(string)
  default     = []
}
