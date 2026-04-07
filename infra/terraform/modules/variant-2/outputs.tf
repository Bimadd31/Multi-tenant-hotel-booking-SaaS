output "namespace" {
  value = kubernetes_namespace.hotel.metadata[0].name
}

output "notification_queue_url" {
  value = aws_sqs_queue.notification.url
}

output "invoice_queue_url" {
  value = aws_sqs_queue.invoice.url
}

output "hook_queue_url" {
  value = aws_sqs_queue.hook.url
}

output "booking_irsa_role_arn" {
  description = "IAM role ARN for booking-service IRSA annotation"
  value       = aws_iam_role.booking_service.arn
}

output "lambda_notification_arn" {
  value = aws_lambda_function.notification.arn
}

output "lambda_invoice_arn" {
  value = aws_lambda_function.invoice.arn
}

output "lambda_hook_arn" {
  value = aws_lambda_function.hook.arn
}
