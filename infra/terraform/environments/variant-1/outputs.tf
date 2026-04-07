output "cluster_name" {
  value = module.eks.cluster_name
}

output "rds_endpoint" {
  value = module.base.rds_endpoint
}

output "invoices_bucket" {
  value = module.base.invoices_bucket_name
}

output "api_gateway_lb" {
  description = "Run: kubectl get svc -n hotel api-gateway to get the LB hostname"
  value       = "kubectl get svc -n hotel api-gateway -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'"
}
