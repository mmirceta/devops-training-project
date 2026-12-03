# Everything the hub needs for an Argo CD cluster Secret.
output "server" {
  value     = var.host
  sensitive = true
}

output "ca_data" {
  description = "Base64-encoded cluster CA, as Argo CD's tlsClientConfig.caData expects."
  value       = var.cluster_ca_certificate
  sensitive   = true
}

output "bearer_token" {
  value     = kubernetes_secret_v1.argocd_manager_token.data["token"]
  sensitive = true
}
