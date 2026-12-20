variable "project_id" {
  type        = string
  description = "The GCP project to work in. Set via TF_VAR_project_id."
}

variable "region" {
  type        = string
  description = "Default region for the google provider. Set via TF_VAR_region."
  default     = "us-central1"
}
