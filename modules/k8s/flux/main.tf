terraform {
  required_providers {
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.0"
    }
  }
}

provider "helm" {
  kubernetes {
    host                   = var.host
    client_certificate     = base64decode(var.client_certificate)
    client_key             = base64decode(var.client_key)
    cluster_ca_certificate = base64decode(var.cluster_ca_certificate)
  }
}

# Flux is being removed. The flux-system sync release went first; this
# change removes the controllers and their CRDs (the flux2 chart deletes its
# CRDs on uninstall). No resources are left, so the next change can delete
# this module and the 07-flux unit without leaving anything in the cluster.
# The flux-system namespace stays (Helm does not delete namespaces it
# created); delete it by hand.
