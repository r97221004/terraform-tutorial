output "image_name" {
  description = "The image that the family points to now."
  value       = data.google_compute_image.ubuntu.name
}
