output "namespace" {
  value = kubernetes_namespace.hotel.metadata[0].name
}

output "rabbitmq_service" {
  description = "In-cluster RabbitMQ service hostname"
  value       = "rabbitmq.${kubernetes_namespace.hotel.metadata[0].name}.svc.cluster.local"
}
