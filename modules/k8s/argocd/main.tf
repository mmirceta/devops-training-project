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

provider "helm" {
  kubernetes {
    host                   = var.host
    client_certificate     = base64decode(var.client_certificate)
    client_key             = base64decode(var.client_key)
    cluster_ca_certificate = base64decode(var.cluster_ca_certificate)
  }
}

provider "kubernetes" {
  host                   = var.host
  client_certificate     = base64decode(var.client_certificate)
  client_key             = base64decode(var.client_key)
  cluster_ca_certificate = base64decode(var.cluster_ca_certificate)
}

# Argo CD next to Flux, as a side-by-side comparison. The two must never
# manage the same objects: Flux owns nginx, apache and Headlamp
# (mmirceta/fluxcd), Argo CD only what is in its own repo.
resource "helm_release" "argocd" {
  name             = "argocd"
  namespace        = "argocd"
  create_namespace = true
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.chart_version

  values = [yamlencode({
    global = {
      domain = var.hostname
    }

    configs = {
      params = {
        # TLS ends at the shared Gateway (wildcard *.mapko.dev cert), so
        # argocd-server serves plain HTTP behind it. The argocd CLI then
        # needs --grpc-web, because the HTTPRoute carries HTTP only.
        "server.insecure" = true
      }

      # SSO with Entra ID through Argo CD's own OIDC client, so no Dex.
      # The app registration and its role groups are made by hand with az
      # (the CI service principal has no Microsoft Graph permissions); only
      # their IDs come in here. Only groups assigned to the enterprise app
      # are put in the token's groups claim (groupMembershipClaims =
      # ApplicationGroup), so the claim stays small. User assignment is NOT
      # required on the enterprise app: with it, Entra blocks user consent
      # and asks for admin approval. Any tenant user can sign in, but the RBAC
      # below gives users outside the two groups no access.
      cm = {
        "oidc.config" = yamlencode({
          name     = "Entra ID"
          issuer   = "https://login.microsoftonline.com/${var.oidc_tenant_id}/v2.0"
          clientID = var.oidc_client_id
          # Argo CD replaces $<key> with that key of the argocd-secret Secret.
          clientSecret    = "$oidc.azure.clientSecret"
          requestedScopes = ["openid", "profile", "email"]
          requestedIDTokenClaims = {
            groups = { essential = true }
          }
        })
      }

      # Entra puts group object IDs, not names, in the groups claim.
      # Signed-in users in neither group get no access at all.
      rbac = {
        "policy.default" = ""
        "scopes"         = "[groups, email]"
        "policy.csv" = join("\n", concat(
          [for g in var.oidc_admin_group_ids : "g, ${g}, role:admin"],
          [for g in var.oidc_readonly_group_ids : "g, ${g}, role:readonly"],
        ))
      }

      secret = {
        extra = {
          "oidc.azure.clientSecret" = var.oidc_client_secret
        }
      }
    }

    # The built-in admin user stays as break-glass login next to SSO; its
    # initial password is in the argocd-initial-admin-secret Secret.
    dex           = { enabled = false }
    notifications = { enabled = false }

    # Small requests: the single applications node already runs Flux and
    # Headlamp.
    controller = {
      resources = { requests = { cpu = "50m", memory = "256Mi" } }
    }
    repoServer = {
      resources = { requests = { cpu = "25m", memory = "128Mi" } }
    }
    applicationSet = {
      resources = { requests = { cpu = "10m", memory = "64Mi" } }
    }
    redis = {
      resources = { requests = { cpu = "10m", memory = "64Mi" } }
    }

    server = {
      resources = { requests = { cpu = "25m", memory = "128Mi" } }

      # Public UI on the shared Gateway, HTTPS listener only so the admin
      # password never travels over plain HTTP. external-dns creates the
      # DNS record from the hostname.
      httproute = {
        enabled = true
        parentRefs = [{
          name        = "gateway"
          namespace   = "nginx-gateway"
          sectionName = "https"
        }]
        hostnames = [var.hostname]
      }
    }
  })]
}

# Root Application pointing Argo CD at its GitOps repo. Rendered through
# the argocd-apps chart instead of kubernetes_manifest, which would need
# the Application CRD to exist at plan time (same reason Flux uses
# flux2-sync). Public repo over HTTPS, so no repository credentials.
resource "helm_release" "argocd_apps" {
  name       = "argocd-apps"
  namespace  = helm_release.argocd.namespace
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = var.apps_chart_version

  values = [yamlencode({
    applications = {
      root = {
        namespace = helm_release.argocd.namespace
        project   = "default"
        source = {
          repoURL        = var.git_url
          targetRevision = var.git_branch
          path           = var.git_path
          # Top-level files only. With git_path = "bootstrap" those are the
          # per-environment apps of apps (bootstrap/<env>.yaml), each of
          # which syncs the top-level Applications of <env>/.
          directory = { recurse = false }
        }
        destination = {
          server = "https://kubernetes.default.svc"
        }
        syncPolicy = {
          # Like Flux's prune: objects removed from git are deleted from
          # the cluster, and manual changes are reverted.
          automated = {
            prune    = true
            selfHeal = true
          }
        }
      }
    }
  })]
}

# Remote clusters this Argo CD deploys to (hub and spoke). Argo CD picks up
# any Secret in its namespace labelled secret-type=cluster; Applications
# then target it with destination.name. The token comes from the spoke's
# argocd-manager unit state, never from git.
resource "kubernetes_secret_v1" "cluster" {
  # Only the names are needed to plan for_each; the values stay sensitive.
  for_each = nonsensitive(toset(keys(var.remote_clusters)))

  metadata {
    name      = "cluster-${each.key}"
    namespace = helm_release.argocd.namespace
    labels = {
      "argocd.argoproj.io/secret-type" = "cluster"
    }
  }

  data = {
    name   = each.key
    server = var.remote_clusters[each.key].server
    config = jsonencode({
      bearerToken = var.remote_clusters[each.key].bearer_token
      tlsClientConfig = {
        insecure = false
        caData   = var.remote_clusters[each.key].ca_data
      }
    })
  }
}
