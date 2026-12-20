# Who is running Terraform?
data "google_client_openid_userinfo" "current" {}

# Which project is it working in? Without arguments, the provider's own.
data "google_project" "current" {}

# Which region is the provider set to?
# This one also holds an access token: never output all of it.
data "google_client_config" "current" {}
