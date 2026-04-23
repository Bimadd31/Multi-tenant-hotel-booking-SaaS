###############################################################################
# Bootstrap — creates the S3 bucket + DynamoDB table for Terraform remote state.
# Run ONCE before any environment apply:
#   cd infra/terraform/bootstrap
#   terraform init && terraform apply
###############################################################################

terraform {
  required_version = ">= 1.9"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "eu-west-1"
}

resource "aws_s3_bucket" "tfstate" {
  bucket        = "hotel-saas-tfstate-593970663073-euwest-1"
  force_destroy = false

  tags = {
    project = "hotel-saas"
    managed = "terraform"
  }
}

resource "aws_s3_bucket_versioning" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "tfstate" {
  bucket                  = aws_s3_bucket.tfstate.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_dynamodb_table" "tfstate_lock" {
  name         = "hotel-saas-tfstate-lock"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "LockID"

  attribute {
    name = "LockID"
    type = "S"
  }

  tags = {
    project = "hotel-saas"
    managed = "terraform"
  }
}

# Separate S3 bucket for Lambda JARs (variant-2 only)
resource "aws_s3_bucket" "lambda_jars" {
  bucket        = "hotel-saas-lambda-jars-593970663073-euwest-1"
  force_destroy = true

  tags = {
    project = "hotel-saas"
    variant = "v2"
    managed = "terraform"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "lambda_jars" {
  bucket = aws_s3_bucket.lambda_jars.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "lambda_jars" {
  bucket                  = aws_s3_bucket.lambda_jars.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# ── GitHub Actions CI role — Lambda JAR upload permission ─────────────────────
# The hotel-saas-github-ci role is created outside Terraform (OIDC setup).
# This inline policy adds the missing s3:PutObject on the Lambda JARs bucket.

resource "aws_iam_role_policy" "github_ci_lambda_jars" {
  name = "lambda-jar-upload"
  role = "hotel-saas-github-ci"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["s3:PutObject", "s3:GetObject"]
      Resource = "${aws_s3_bucket.lambda_jars.arn}/*"
    }]
  })
}
