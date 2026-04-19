###############################################################################
# Environment: variant-1
# Wires: base → eks-cluster → variant-1 modules
###############################################################################

terraform {
  required_version = ">= 1.9"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.14"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.31"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }

  backend "s3" {
    bucket         = "hotel-saas-tfstate-593970663073-euwest-1"
    key            = "variant-1/terraform.tfstate"
    region         = "eu-west-1"
    encrypt        = true
    dynamodb_table = "hotel-saas-tfstate-lock"
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = {
      project = "hotel-saas"
      variant = "v1"
    }
  }
}

# ── Base (VPC, RDS, S3) ───────────────────────────────────────────────────────

module "base" {
  source                 = "../../modules/base"
  project                = var.project
  region                 = var.region
  variant                = "v1"
  db_password            = var.db_password
  grafana_admin_password = var.grafana_admin_password
}

# ── EKS Cluster ───────────────────────────────────────────────────────────────

module "eks" {
  source             = "../../modules/eks-cluster"
  project            = var.project
  variant            = "v1"
  region             = var.region
  vpc_id             = module.base.vpc_id
  private_subnet_ids = module.base.private_subnet_ids
  rds_sg_id          = module.base.rds_sg_id

  # Restrict to AZs where Spot is confirmed available

  node_group_subnet_ids = [
    "subnet-021afd25473495674",  # eu-west-1c
    "subnet-06c70abeff7a5d7de",  # eu-west-1b
  ]
}

provider "helm" {
  kubernetes {
    host                   = module.eks.cluster_endpoint
    cluster_ca_certificate = base64decode(module.eks.cluster_ca)
    exec {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", module.eks.cluster_name]
    }
  }
}

provider "kubernetes" {
  host                   = module.eks.cluster_endpoint
  cluster_ca_certificate = base64decode(module.eks.cluster_ca)
  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--cluster-name", module.eks.cluster_name]
  }
}

# ── Observability (kube-prometheus-stack) ─────────────────────────────────────
# Installed as part of the base module via the helm provider above.
# The base module's helm_release.kube_prometheus runs against this cluster.

# ── Variant-1 services ────────────────────────────────────────────────────────

module "variant1" {
  source           = "../../modules/variant-1"
  project          = var.project
  region           = var.region
  cluster_name     = module.eks.cluster_name
  cluster_endpoint = module.eks.cluster_endpoint
  cluster_ca       = module.eks.cluster_ca
  ecr_registry      = var.ecr_registry
  image_tag         = var.image_tag
  rds_endpoint      = module.base.rds_endpoint
  rds_password      = var.db_password
  rabbitmq_password = var.rabbitmq_password
  jwt_secret        = var.jwt_secret
}
