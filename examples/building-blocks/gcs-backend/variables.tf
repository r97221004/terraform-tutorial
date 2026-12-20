variable "project_id" {
  type        = string
  description = "The GCP project to create the bucket in."
}

variable "region" {
  type        = string
  description = "Default region for the google provider."
  default     = "us-central1"
}
