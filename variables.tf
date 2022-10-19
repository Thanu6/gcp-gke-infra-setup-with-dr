variable "project_id" {
  description = "Existing Google Cloud project ID."
  type        = string
}

variable "name_prefix" {
  description = "Short lowercase prefix used for resource names."
  type        = string

  validation {
    condition     = can(regex("^[a-z]([-a-z0-9]{0,12}[a-z0-9])?$", var.name_prefix))
    error_message = "Use 1-14 lowercase letters, digits or hyphens, starting with a letter and ending with a letter or digit."
  }
}

variable "deployment_mode" {
  description = "primary for Mumbai or recovery for Singapore; use separate state for each."
  type        = string
  default     = "primary"

  validation {
    condition     = contains(["primary", "recovery"], var.deployment_mode)
    error_message = "deployment_mode must be primary or recovery."
  }
}

variable "enable_recovery_cluster" {
  description = "Create the recovery GKE cluster; primary always has a cluster."
  type        = bool
  default     = false
}

variable "enable_recovery_database" {
  description = "Create an empty recovery database instance as a manual restore target."
  type        = bool
  default     = false
}

variable "kubernetes_version" {
  description = "Minimum GKE control-plane version; replace the historic default before a new deployment."
  type        = string
  default     = "1.24.5-gke.600"
}

variable "authorized_control_plane_cidrs" {
  description = "Additional CIDR ranges allowed to reach the private GKE control plane, with network connectivity."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for cidr in var.authorized_control_plane_cidrs : can(cidrhost(cidr, 0))])
    error_message = "Every authorized control-plane range must be a valid CIDR."
  }
}
