variable "project_id" {
  type        = string
  description = "The GCP project to build in. Set via TF_VAR_project_id."
}

variable "region" {
  type        = string
  description = "Region for the subnet and the VM. Set via TF_VAR_region."
  default     = "us-central1"
}
