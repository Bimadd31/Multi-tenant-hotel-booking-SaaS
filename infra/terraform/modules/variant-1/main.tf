###############################################################################
# Variant-1 module — Helm core services + extension containers + RabbitMQ
#
# Deploys to an existing EKS cluster (cluster_name / cluster_endpoint / cluster_ca
# passed in from the environment root module).
#
# HPA:
#   booking-service:       2→8 replicas  @ 60% CPU
#   notification-service:  1→5 replicas  @ 60% CPU
###############################################################################

terraform {
  required_providers {
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.14"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.31"
    }
  }
}

locals {
  name_prefix = "${var.project}-v1"
  common_labels = {
    "app.kubernetes.io/managed-by" = "terraform"
    variant                        = "v1"
  }
}

# ── Namespaces ────────────────────────────────────────────────────────────────

resource "kubernetes_namespace" "hotel" {
  metadata {
    name   = "hotel"
    labels = local.common_labels
  }
}

# ── RabbitMQ (Bitnami chart) ──────────────────────────────────────────────────

resource "helm_release" "rabbitmq" {
  name             = "rabbitmq"
  repository       = "https://charts.bitnami.com/bitnami"
  chart            = "rabbitmq"
  version          = "16.0.14"
  namespace        = kubernetes_namespace.hotel.metadata[0].name
  timeout         = 1800
  wait            = false
  wait_for_jobs   = false
  atomic          = false
  cleanup_on_fail = false

  set {
    name  = "auth.username"
    value = var.rabbitmq_username
  }
  set {
    name  = "auth.password"
    value = var.rabbitmq_password
  }
  set {
    name  = "persistence.enabled"
    value = "false"
  }
  set {
    name  = "replicaCount"
    value = "1"
  }
  set {
    name  = "metrics.enabled"
    value = "true"
  }
  # expose as ClusterIP service named "rabbitmq"
  set {
    name  = "service.type"
    value = "ClusterIP"
  }
}

# ── Core services Helm release ────────────────────────────────────────────────

resource "helm_release" "core" {
  name      = "hotel-core"
  chart     = "${path.module}/../../../helm/core"
  namespace = kubernetes_namespace.hotel.metadata[0].name
  timeout   = 600

  values = [
    file("${path.module}/../../../helm/core/values-v1.yaml")
  ]

  set {
    name  = "global.imageRegistry"
    value = var.ecr_registry
  }
  set {
    name  = "global.imageTag"
    value = var.image_tag
  }
  set {
    name  = "global.awsRegion"
    value = var.region
  }
  set {
    name  = "global.db.host"
    value = split(":", var.rds_endpoint)[0]
  }
  set {
    name  = "global.db.password"
    value = var.rds_password
  }
  set {
    name  = "apiGateway.jwtSecret"
    value = var.jwt_secret
  }

  depends_on = [helm_release.rabbitmq]
}

# ── Extension services Helm release ───────────────────────────────────────────

resource "helm_release" "extensions_v1" {
  name      = "hotel-extensions"
  chart     = "${path.module}/../../../helm/extensions-v1"
  namespace = kubernetes_namespace.hotel.metadata[0].name
  timeout   = 600

  set {
    name  = "global.imageRegistry"
    value = var.ecr_registry
  }
  set {
    name  = "global.imageTag"
    value = var.image_tag
  }
  set {
    name  = "global.db.host"
    value = split(":", var.rds_endpoint)[0]
  }
  set {
    name  = "global.db.password"
    value = var.rds_password
  }
  set {
    name  = "awsRegion"
    value = var.region
  }

  depends_on = [helm_release.core]
}

# ── HPA — booking-service ─────────────────────────────────────────────────────

resource "kubernetes_horizontal_pod_autoscaler_v2" "booking" {
  metadata {
    name      = "booking-service-hpa"
    namespace = kubernetes_namespace.hotel.metadata[0].name
  }
  spec {
    scale_target_ref {
      api_version = "apps/v1"
      kind        = "Deployment"
      name        = "booking-service"
    }
    min_replicas = 2
    max_replicas = 8
    metric {
      type = "Resource"
      resource {
        name = "cpu"
        target {
          type                = "Utilization"
          average_utilization = 60
        }
      }
    }
  }
  depends_on = [helm_release.core]
}

# ── HPA — notification-service ────────────────────────────────────────────────

resource "kubernetes_horizontal_pod_autoscaler_v2" "notification" {
  metadata {
    name      = "notification-service-hpa"
    namespace = kubernetes_namespace.hotel.metadata[0].name
  }
  spec {
    scale_target_ref {
      api_version = "apps/v1"
      kind        = "Deployment"
      name        = "notification-service"
    }
    min_replicas = 1
    max_replicas = 5
    metric {
      type = "Resource"
      resource {
        name = "cpu"
        target {
          type                = "Utilization"
          average_utilization = 60
        }
      }
    }
  }
  depends_on = [helm_release.extensions_v1]
}
