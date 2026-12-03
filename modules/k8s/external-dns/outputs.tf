output "namespace" {
  value = kubernetes_namespace.external_dns.metadata[0].name
}
