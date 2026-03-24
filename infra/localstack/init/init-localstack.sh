#!/bin/bash
# LocalStack init script — runs automatically on container startup.
# Creates all AWS resources needed for both V1 (S3 only) and V2 (S3 + SQS).
# LocalStack mounts this directory at /etc/localstack/init/ready.d/

set -e

echo "[localstack-init] Starting resource creation..."

# ── S3 — invoice bucket (both V1 and V2) ─────────────────────────────────────
awslocal s3 mb s3://invoices-local
awslocal s3api put-bucket-versioning \
  --bucket invoices-local \
  --versioning-configuration Status=Enabled

echo "[localstack-init] S3 bucket 'invoices-local' created with versioning."

# ── SQS — extension service queues (V2 only, harmless in V1) ─────────────────
# Each queue has a Dead Letter Queue for failed processing

# Notification queue
awslocal sqs create-queue --queue-name notification-queue-dlq
awslocal sqs create-queue \
  --queue-name notification-queue \
  --attributes '{
    "VisibilityTimeout": "30",
    "ReceiveMessageWaitTimeSeconds": "5",
    "RedrivePolicy": "{\"deadLetterTargetArn\":\"arn:aws:sqs:eu-north-1:000000000000:notification-queue-dlq\",\"maxReceiveCount\":\"3\"}"
  }'

# Invoice queue
awslocal sqs create-queue --queue-name invoice-queue-dlq
awslocal sqs create-queue \
  --queue-name invoice-queue \
  --attributes '{
    "VisibilityTimeout": "60",
    "ReceiveMessageWaitTimeSeconds": "5",
    "RedrivePolicy": "{\"deadLetterTargetArn\":\"arn:aws:sqs:eu-north-1:000000000000:invoice-queue-dlq\",\"maxReceiveCount\":\"3\"}"
  }'

# Customization hook queue
awslocal sqs create-queue --queue-name hook-queue-dlq
awslocal sqs create-queue \
  --queue-name hook-queue \
  --attributes '{
    "VisibilityTimeout": "30",
    "ReceiveMessageWaitTimeSeconds": "5",
    "RedrivePolicy": "{\"deadLetterTargetArn\":\"arn:aws:sqs:eu-north-1:000000000000:hook-queue-dlq\",\"maxReceiveCount\":\"3\"}"
  }'

echo "[localstack-init] SQS queues created: notification-queue, invoice-queue, hook-queue (+ DLQs)."
echo "[localstack-init] Init complete."
