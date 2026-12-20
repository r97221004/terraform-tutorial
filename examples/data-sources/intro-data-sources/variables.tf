variable "project_id" {
  type        = string
  description = "The GCP project to work in. Set via TF_VAR_project_id."
}

variable "shared_bucket" {
  type        = string
  description = "Name of a bucket that another team manages. Set via TF_VAR_shared_bucket."
}
