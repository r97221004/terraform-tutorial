output "url" {
  description = "The website's main page."
  value       = "https://storage.googleapis.com/${google_storage_bucket.website.name}/index.html"
}
