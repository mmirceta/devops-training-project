terraform {
  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.0"
    }
    helm = {
      source  = "hashicorp/helm"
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

provider "helm" {
  kubernetes {
    host                   = var.host
    client_certificate     = base64decode(var.client_certificate)
    client_key             = base64decode(var.client_key)
    cluster_ca_certificate = base64decode(var.cluster_ca_certificate)
  }
}

resource "kubernetes_namespace" "external_dns" {
  metadata {
    name = "external-dns"
  }
}

# Same Cloudflare token cert-manager uses; external-dns additionally needs
# Zone:Zone:Read to look up the zone.
resource "kubernetes_secret" "cloudflare_api_token" {
  metadata {
    name      = "cloudflare-api-token"
    namespace = kubernetes_namespace.external_dns.metadata[0].name
  }

  data = {
    api-token = var.cloudflare_api_token
  }
}

# The external-dns chart is installed by Argo CD now (mmirceta/argocd,
# dev/external-dns.yaml), which adopted the running objects. This only
# forgets the helm_release; destroy = false keeps the release installed.
# Terraform still owns the namespace and the Cloudflare token Secret.
removed {
  from = helm_release.external_dns

  lifecycle {
    destroy = false
  }
}
