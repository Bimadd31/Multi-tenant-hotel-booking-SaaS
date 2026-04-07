output "cluster_name" {
  value = module.eks.cluster_name
}

output "rds_endpoint" {
  value = module.base.rds_endpoint
}

output "invoices_bucket" {
  value = module.base.invoices_bucket_name
}

output "notification_queue_url" {
  value = module.variant2.notification_queue_url
}

output "invoice_queue_url" {
  value = module.variant2.invoice_queue_url
}

output "hook_queue_url" {
  value = module.variant2.hook_queue_url
}

output "booking_irsa_role_arn" {
  value = module.variant2.booking_irsa_role_arn
}

output "api_gateway_lb" {
  description = "Run: kubectl get svc -n hotel api-gateway to get the LB hostname"
  value       = "kubectl get svc -n hotel api-gateway -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'"
}
