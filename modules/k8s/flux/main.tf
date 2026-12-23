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

# Flux controllers and CRDs: source-controller (fetches git repos and Helm
# charts), kustomize-controller (applies manifests) and helm-controller
# (installs HelmReleases, e.g. Headlamp from the GitOps repo). The rest stay
# off to save requests on the applications node pool. Enable
# notificationController for alerts and the image* controllers for image
# update automation.
resource "helm_release" "flux" {
  name             = "flux2"
  namespace        = "flux-system"
  create_namespace = true
  repository       = "https://fluxcd-community.github.io/helm-charts"
  chart            = "flux2"
  version          = var.chart_version

  values = [yamlencode({
    sourceController          = { create = true }
    kustomizeController       = { create = true }
    helmController            = { create = true }
    notificationController    = { create = false }
    imageAutomationController = { create = false }
    imageReflectionController = { create = false }
  })]
}

# The flux-system GitRepository + Kustomization (flux2-sync release) were
# removed first, on their own: the controllers above must still run when
# they are deleted, so kustomize-controller can finish its finalizer. The
# controllers and CRDs go in the next change, then this unit.
