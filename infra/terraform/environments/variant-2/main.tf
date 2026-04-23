###############################################################################
# Environment: variant-2
# Wires: base → eks-cluster → variant-2 modules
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
    key            = "variant-2/terraform.tfstate"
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
      variant = "v2"
    }
  }
}

# ── Base (VPC, RDS, S3) ───────────────────────────────────────────────────────

module "base" {
  source                 = "../../modules/base"
  project                = var.project
  region                 = var.region
  variant                = "v2"
  db_password            = var.db_password
  grafana_admin_password = var.grafana_admin_password
}

# ── EKS Cluster ───────────────────────────────────────────────────────────────

module "eks" {
  source             = "../../modules/eks-cluster"
  project            = var.project
  variant            = "v2"
  region             = var.region
  vpc_id             = module.base.vpc_id
  private_subnet_ids = module.base.private_subnet_ids
  rds_sg_id          = module.base.rds_sg_id
  admin_iam_arns     = ["arn:aws:iam::593970663073:user/bimadd31"]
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

# ── Variant-2 services ────────────────────────────────────────────────────────

module "variant2" {
  source                   = "../../modules/variant-2"
  project                  = var.project
  region                   = var.region
  cluster_name             = module.eks.cluster_name
  cluster_endpoint         = module.eks.cluster_endpoint
  cluster_ca               = module.eks.cluster_ca
  ecr_registry             = var.ecr_registry
  image_tag                = var.image_tag
  rds_endpoint             = module.base.rds_endpoint
  rds_password             = var.db_password
  invoices_bucket_name     = module.base.invoices_bucket_name
  private_subnet_ids       = module.base.private_subnet_ids
  node_sg_id               = module.eks.node_sg_id
  vpc_id                   = module.base.vpc_id
  oidc_provider_arn        = module.eks.oidc_provider_arn
  oidc_provider_url        = module.eks.oidc_provider_url
  lambda_jar_s3_bucket      = var.lambda_jar_s3_bucket
  lambda_jar_s3_key_prefix  = var.lambda_jar_s3_key_prefix
  jwt_secret                = var.jwt_secret
  tenant_service_cluster_ip = var.tenant_service_cluster_ip

  depends_on = [module.eks]
}
