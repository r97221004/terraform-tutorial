variable "project_id" {
  type        = string
  description = "The GCP project the google provider works in."
}

variable "region" {
  type        = string
  description = "Region for the default google provider configuration."
  default     = "us-central1"
}
