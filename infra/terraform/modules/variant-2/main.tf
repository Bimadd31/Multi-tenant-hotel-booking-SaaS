###############################################################################
# Variant-2 module — SQS queues + Lambda functions (SnapStart) + IAM IRSA
#
# Extension services (notification, invoice, customization-hook) run as Lambda
# functions instead of EKS containers.
# booking-service runs on EKS with BROKER_TYPE=sqs.
#
# Lambda config:
#   runtime:  java21
#   memory:   512 MB
#   timeout:  30 s (60 s for invoice — PDFBox takes longer)
#   SnapStart: PublishedVersions
#   VPC:      private subnets (access to RDS)
#   DLQ:      per queue, maxReceiveCount=3
###############################################################################

terraform {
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
  }
}

data "aws_caller_identity" "current" {}

locals {
  name_prefix = "${var.project}-v2"
  common_tags = {
    project = var.project
    variant = "v2"
    managed = "terraform"
  }
}

# ── Namespaces ────────────────────────────────────────────────────────────────

resource "kubernetes_namespace" "hotel" {
  metadata {
    name = "hotel"
    labels = {
      "app.kubernetes.io/managed-by" = "terraform"
      variant                        = "v2"
    }
  }
}

# ── SQS — Dead Letter Queues ──────────────────────────────────────────────────

resource "aws_sqs_queue" "notification_dlq" {
  name                      = "${local.name_prefix}-notification-dlq"
  message_retention_seconds = 1209600   # 14 days
  tags                      = local.common_tags
}

resource "aws_sqs_queue" "invoice_dlq" {
  name                      = "${local.name_prefix}-invoice-dlq"
  message_retention_seconds = 1209600
  tags                      = local.common_tags
}

resource "aws_sqs_queue" "hook_dlq" {
  name                      = "${local.name_prefix}-hook-dlq"
  message_retention_seconds = 1209600
  tags                      = local.common_tags
}

# ── SQS — Main queues ─────────────────────────────────────────────────────────

resource "aws_sqs_queue" "notification" {
  name                       = "${local.name_prefix}-notification-queue"
  visibility_timeout_seconds = 30
  receive_wait_time_seconds  = 5
  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.notification_dlq.arn
    maxReceiveCount     = 3
  })
  tags = local.common_tags
}

resource "aws_sqs_queue" "invoice" {
  name                       = "${local.name_prefix}-invoice-queue"
  visibility_timeout_seconds = 60
  receive_wait_time_seconds  = 5
  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.invoice_dlq.arn
    maxReceiveCount     = 3
  })
  tags = local.common_tags
}

resource "aws_sqs_queue" "hook" {
  name                       = "${local.name_prefix}-hook-queue"
  visibility_timeout_seconds = 30
  receive_wait_time_seconds  = 5
  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.hook_dlq.arn
    maxReceiveCount     = 3
  })
  tags = local.common_tags
}

# ── Lambda security group ─────────────────────────────────────────────────────

resource "aws_security_group" "lambda" {
  name        = "${local.name_prefix}-lambda-sg"
  description = "Lambda functions SG - outbound to RDS and SQS"
  vpc_id      = var.vpc_id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_tags, { Name = "${local.name_prefix}-lambda-sg" })
}

# ── EKS worker node ingress — allow Lambda to reach tenant-service ────────────

resource "aws_security_group_rule" "lambda_to_eks" {
  type                     = "ingress"
  from_port                = 8080
  to_port                  = 8080
  protocol                 = "tcp"
  security_group_id        = var.node_sg_id
  source_security_group_id = aws_security_group.lambda.id
  description              = "Allow Lambda functions to reach tenant-service on EKS worker nodes"
}

# ── IAM — Lambda execution role (shared by all 3 functions) ──────────────────

data "aws_iam_policy_document" "lambda_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "lambda_exec" {
  name               = "${local.name_prefix}-lambda-exec"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json
  tags               = local.common_tags
}

resource "aws_iam_role_policy_attachment" "lambda_vpc" {
  role       = aws_iam_role.lambda_exec.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

resource "aws_iam_role_policy" "lambda_custom" {
  name = "lambda-custom-policy"
  role = aws_iam_role.lambda_exec.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # SQS — consume from all 3 queues + DLQs
      {
        Effect = "Allow"
        Action = [
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage",
          "sqs:GetQueueAttributes",
          "sqs:ChangeMessageVisibility"
        ]
        Resource = [
          aws_sqs_queue.notification.arn,
          aws_sqs_queue.invoice.arn,
          aws_sqs_queue.hook.arn,
          aws_sqs_queue.notification_dlq.arn,
          aws_sqs_queue.invoice_dlq.arn,
          aws_sqs_queue.hook_dlq.arn,
        ]
      },
      # S3 — invoice-service writes PDFs
      {
        Effect   = "Allow"
        Action   = ["s3:PutObject", "s3:GetObject"]
        Resource = "arn:aws:s3:::${var.invoices_bucket_name}/*"
      },
      # CloudWatch Logs
      {
        Effect   = "Allow"
        Action   = ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = "arn:aws:logs:*:*:*"
      }
    ]
  })
}

# ── Lambda CloudWatch Log Groups (explicit so variant tag is applied) ─────────

resource "aws_cloudwatch_log_group" "lambda_notification" {
  name              = "/aws/lambda/${local.name_prefix}-notification"
  retention_in_days = 7
  tags              = local.common_tags
}

resource "aws_cloudwatch_log_group" "lambda_invoice" {
  name              = "/aws/lambda/${local.name_prefix}-invoice"
  retention_in_days = 7
  tags              = local.common_tags
}

resource "aws_cloudwatch_log_group" "lambda_hook" {
  name              = "/aws/lambda/${local.name_prefix}-hook"
  retention_in_days = 7
  tags              = local.common_tags
}

# ── Lambda JAR ETags — detect S3 content changes even when key is unchanged ───

data "aws_s3_object" "notification_jar" {
  bucket = var.lambda_jar_s3_bucket
  key    = "${var.lambda_jar_s3_key_prefix}/notification-service-aws.jar"
}

data "aws_s3_object" "invoice_jar" {
  bucket = var.lambda_jar_s3_bucket
  key    = "${var.lambda_jar_s3_key_prefix}/invoice-service-aws.jar"
}

data "aws_s3_object" "hook_jar" {
  bucket = var.lambda_jar_s3_bucket
  key    = "${var.lambda_jar_s3_key_prefix}/customization-hook-service-aws.jar"
}

# ── Lambda — notification-service ────────────────────────────────────────────

resource "aws_lambda_function" "notification" {
  function_name = "${local.name_prefix}-notification"
  role          = aws_iam_role.lambda_exec.arn
  runtime       = "java21"
  handler       = "com.thesis.hotel.notification.messaging.LambdaHandler"
  memory_size   = 512
  timeout       = 30

  s3_bucket        = var.lambda_jar_s3_bucket
  s3_key           = "${var.lambda_jar_s3_key_prefix}/notification-service-aws.jar"
  source_code_hash = data.aws_s3_object.notification_jar.etag

  snap_start {
    apply_on = "PublishedVersions"
  }

  vpc_config {
    subnet_ids         = var.private_subnet_ids
    security_group_ids = [aws_security_group.lambda.id]
  }

  environment {
    variables = {
      SPRING_DATASOURCE_URL                                = "jdbc:postgresql://${split(":", var.rds_endpoint)[0]}:5432/hotel_registry"
      SPRING_DATASOURCE_USERNAME                           = "hotel"
      SPRING_DATASOURCE_PASSWORD                           = var.rds_password
      SPRING_DATASOURCE_HIKARI_MINIMUM_IDLE                = "0"
      SPRING_DATASOURCE_HIKARI_INITIALIZATION_FAIL_TIMEOUT = "-1"
      SPRING_JPA_DEFER_DATASOURCE_INITIALIZATION           = "true"
      SPRING_AUTOCONFIGURE_EXCLUDE                         = "org.springframework.boot.autoconfigure.amqp.RabbitAutoConfiguration,org.springframework.amqp.rabbit.config.RabbitBootstrapConfiguration"
      TENANT_SERVICE_URL                                   = "http://tenant-service.hotel.svc.cluster.local:8080"
      BROKER_TYPE                                          = "sqs"
      MAIN_CLASS                                           = "com.thesis.hotel.notification.NotificationServiceApplication"
    }
  }

  publish = true

  timeouts {
    create = "25m"
    update = "25m"
  }

  tags       = local.common_tags
  depends_on = [aws_cloudwatch_log_group.lambda_notification]
}

resource "aws_lambda_alias" "notification" {
  name             = "live"
  function_name    = aws_lambda_function.notification.function_name
  function_version = aws_lambda_function.notification.version
}

resource "aws_lambda_event_source_mapping" "notification" {
  event_source_arn                   = aws_sqs_queue.notification.arn
  function_name                      = aws_lambda_alias.notification.arn
  batch_size                         = 10
  maximum_batching_window_in_seconds = 5
  function_response_types            = ["ReportBatchItemFailures"]
}

# ── Lambda — invoice-service ──────────────────────────────────────────────────

resource "aws_lambda_function" "invoice" {
  function_name = "${local.name_prefix}-invoice"
  role          = aws_iam_role.lambda_exec.arn
  runtime       = "java21"
  handler       = "com.thesis.hotel.invoice.messaging.LambdaHandler"
  memory_size   = 512
  timeout       = 60   # PDFBox generation can spike

  s3_bucket        = var.lambda_jar_s3_bucket
  s3_key           = "${var.lambda_jar_s3_key_prefix}/invoice-service-aws.jar"
  source_code_hash = data.aws_s3_object.invoice_jar.etag

  snap_start {
    apply_on = "PublishedVersions"
  }

  vpc_config {
    subnet_ids         = var.private_subnet_ids
    security_group_ids = [aws_security_group.lambda.id]
  }

  environment {
    variables = {
      SPRING_DATASOURCE_URL                                = "jdbc:postgresql://${split(":", var.rds_endpoint)[0]}:5432/hotel_registry"
      SPRING_DATASOURCE_USERNAME                           = "hotel"
      SPRING_DATASOURCE_PASSWORD                           = var.rds_password
      SPRING_DATASOURCE_HIKARI_MINIMUM_IDLE                = "0"
      SPRING_DATASOURCE_HIKARI_INITIALIZATION_FAIL_TIMEOUT = "-1"
      SPRING_JPA_DEFER_DATASOURCE_INITIALIZATION           = "true"
      SPRING_AUTOCONFIGURE_EXCLUDE                         = "org.springframework.boot.autoconfigure.amqp.RabbitAutoConfiguration,org.springframework.amqp.rabbit.config.RabbitBootstrapConfiguration"
      TENANT_SERVICE_URL                                   = "http://tenant-service.hotel.svc.cluster.local:8080"
      S3_BUCKET_NAME                                       = var.invoices_bucket_name
      BROKER_TYPE                                          = "sqs"
      MAIN_CLASS                                           = "com.thesis.hotel.invoice.InvoiceServiceApplication"
    }
  }

  publish = true

  timeouts {
    create = "25m"
    update = "25m"
  }

  tags       = local.common_tags
  depends_on = [aws_cloudwatch_log_group.lambda_invoice]
}

resource "aws_lambda_alias" "invoice" {
  name             = "live"
  function_name    = aws_lambda_function.invoice.function_name
  function_version = aws_lambda_function.invoice.version
}

resource "aws_lambda_event_source_mapping" "invoice" {
  event_source_arn                   = aws_sqs_queue.invoice.arn
  function_name                      = aws_lambda_alias.invoice.arn
  batch_size                         = 10
  maximum_batching_window_in_seconds = 5
  function_response_types            = ["ReportBatchItemFailures"]
}

# ── Lambda — customization-hook-service ───────────────────────────────────────

resource "aws_lambda_function" "hook" {
  function_name = "${local.name_prefix}-hook"
  role          = aws_iam_role.lambda_exec.arn
  runtime       = "java21"
  handler       = "com.thesis.hotel.hook.messaging.LambdaHandler"
  memory_size   = 512
  timeout       = 30

  s3_bucket        = var.lambda_jar_s3_bucket
  s3_key           = "${var.lambda_jar_s3_key_prefix}/customization-hook-service-aws.jar"
  source_code_hash = data.aws_s3_object.hook_jar.etag

  snap_start {
    apply_on = "PublishedVersions"
  }

  vpc_config {
    subnet_ids         = var.private_subnet_ids
    security_group_ids = [aws_security_group.lambda.id]
  }

  environment {
    variables = {
      SPRING_DATASOURCE_URL                                = "jdbc:postgresql://${split(":", var.rds_endpoint)[0]}:5432/hotel_registry"
      SPRING_DATASOURCE_USERNAME                           = "hotel"
      SPRING_DATASOURCE_PASSWORD                           = var.rds_password
      SPRING_DATASOURCE_HIKARI_MINIMUM_IDLE                = "0"
      SPRING_DATASOURCE_HIKARI_INITIALIZATION_FAIL_TIMEOUT = "-1"
      SPRING_JPA_DEFER_DATASOURCE_INITIALIZATION           = "true"
      SPRING_AUTOCONFIGURE_EXCLUDE                         = "org.springframework.boot.autoconfigure.amqp.RabbitAutoConfiguration,org.springframework.amqp.rabbit.config.RabbitBootstrapConfiguration"
      TENANT_SERVICE_URL                                   = "http://tenant-service.hotel.svc.cluster.local:8080"
      BROKER_TYPE                                          = "sqs"
      MAIN_CLASS                                           = "com.thesis.hotel.hook.CustomizationHookServiceApplication"
    }
  }

  publish = true

  timeouts {
    create = "25m"
    update = "25m"
  }

  tags       = local.common_tags
  depends_on = [aws_cloudwatch_log_group.lambda_hook]
}

resource "aws_lambda_alias" "hook" {
  name             = "live"
  function_name    = aws_lambda_function.hook.function_name
  function_version = aws_lambda_function.hook.version
}

resource "aws_lambda_event_source_mapping" "hook" {
  event_source_arn                   = aws_sqs_queue.hook.arn
  function_name                      = aws_lambda_alias.hook.arn
  batch_size                         = 10
  maximum_batching_window_in_seconds = 5
  function_response_types            = ["ReportBatchItemFailures"]
}

# ── Core services Helm release (V2 — BROKER_TYPE=sqs) ────────────────────────

resource "helm_release" "core" {
  name      = "hotel-core"
  chart     = "${path.module}/../../../helm/core"
  namespace = kubernetes_namespace.hotel.metadata[0].name
  timeout   = 600

  values = [
    file("${path.module}/../../../helm/core/values.yaml"),
    file("${path.module}/../../../helm/core/values-v2.yaml")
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
  set {
    name  = "bookingService.sqsNotificationQueueUrl"
    value = aws_sqs_queue.notification.url
  }
  set {
    name  = "bookingService.sqsInvoiceQueueUrl"
    value = aws_sqs_queue.invoice.url
  }
  set {
    name  = "bookingService.sqsHookQueueUrl"
    value = aws_sqs_queue.hook.url
  }
}

# ── IRSA — booking-service SQS publish role ───────────────────────────────────

data "aws_iam_policy_document" "booking_irsa_assume" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }
    condition {
      test     = "StringEquals"
      variable = "${var.oidc_provider_url}:sub"
      values   = ["system:serviceaccount:hotel:booking-service"]
    }
  }
}

resource "aws_iam_role" "booking_service" {
  name               = "${local.name_prefix}-booking-irsa"
  assume_role_policy = data.aws_iam_policy_document.booking_irsa_assume.json
  tags               = local.common_tags
}

resource "aws_iam_role_policy" "booking_sqs" {
  name = "booking-sqs-publish"
  role = aws_iam_role.booking_service.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = ["sqs:SendMessage", "sqs:GetQueueUrl"]
        Resource = [
          aws_sqs_queue.notification.arn,
          aws_sqs_queue.invoice.arn,
          aws_sqs_queue.hook.arn,
        ]
      }
    ]
  })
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
