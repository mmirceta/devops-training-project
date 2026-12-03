terraform {
  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.0"
    }
  }
}

provider "kubernetes" {
  host                   = var.host
  client_certificate     = base64decode(var.client_certificate)
  client_key             = base64decode(var.client_key)
  cluster_ca_certificate = base64decode(var.cluster_ca_certificate)
}

# nginx is managed by Argo CD now (mmirceta/argocd, prod/nginx.yaml →
# Application prod-nginx on the dev hub), which adopted the running objects.
# These removed blocks only forget the resources from state: in OpenTofu
# (1.8 in CI) a removed block never destroys. Once applied on prod, the
# landing-zone/k8s/prod/01-nginx unit and this module can be deleted.

removed {
  from = kubernetes_namespace.nginx
}

removed {
  from = kubernetes_service_account.nginx_vault
}

removed {
  from = kubernetes_manifest.nginx_vault_secrets
}

removed {
  from = kubernetes_config_map.nginx_config
}

removed {
  from = kubernetes_deployment.nginx
}

removed {
  from = kubernetes_horizontal_pod_autoscaler_v2.nginx
}

removed {
  from = kubernetes_service.nginx
}

removed {
  from = kubernetes_ingress_v1.nginx
}

removed {
  from = kubernetes_manifest.nginx_http_route
}
