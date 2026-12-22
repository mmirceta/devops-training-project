variable "host" {
  type      = string
  sensitive = true
}

variable "client_certificate" {
  type      = string
  sensitive = true
}

variable "client_key" {
  type      = string
  sensitive = true
}

variable "cluster_ca_certificate" {
  type      = string
  sensitive = true
}

variable "chart_version" {
  description = "argo-cd chart version (argoproj/argo-helm). 10.17.2 ships Argo CD v3.6.1."
  type        = string
  default     = "10.17.2"
}

variable "apps_chart_version" {
  description = "argocd-apps chart version, renders the root Application."
  type        = string
  default     = "2.0.8"
}

variable "hostname" {
  description = "Public hostname of the Argo CD UI, served through the shared Gateway's HTTPS listener."
  type        = string
}

variable "git_url" {
  description = "HTTPS URL of the GitOps repo. Must be public: no repository credentials are configured."
  type        = string
}

variable "git_branch" {
  type    = string
  default = "main"
}

variable "git_path" {
  description = "Folder in the GitOps repo whose top-level Application manifests the root Application syncs, e.g. bootstrap."
  type        = string
}

variable "remote_clusters" {
  description = "Clusters to register in Argo CD besides in-cluster, keyed by the name Applications use in destination.name. ca_data is the base64 CA, bearer_token a ServiceAccount token."
  type = map(object({
    server       = string
    ca_data      = string
    bearer_token = string
  }))
  default   = {}
  sensitive = true
}

variable "oidc_tenant_id" {
  description = "Entra ID tenant of the Argo CD SSO app registration."
  type        = string
}

variable "oidc_client_id" {
  description = "Application (client) ID of the Argo CD SSO app registration."
  type        = string
}

variable "oidc_client_secret" {
  description = "Client secret of the Argo CD SSO app registration. Set via TF_VAR_argocd_oidc_client_secret (GitHub secret); never in git."
  type        = string
  sensitive   = true
}

variable "oidc_admin_group_ids" {
  description = "Object IDs of Entra groups that get role:admin in Argo CD."
  type        = list(string)
  default     = []
}

variable "oidc_readonly_group_ids" {
  description = "Object IDs of Entra groups that get role:readonly in Argo CD."
  type        = list(string)
  default     = []
}
