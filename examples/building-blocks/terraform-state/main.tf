# Everything here runs on your machine: no cloud account needed.

resource "random_id" "suffix" {
  byte_length = 4
}

# A secret. Terraform hides it in plan output, but not in the state file.
resource "random_password" "db" {
  length  = 16
  special = false
}

# A real file on disk: the "real-world object" for this chapter.
resource "local_file" "app_config" {
  filename = "${path.module}/out/app.conf"
  content  = "name=app-${random_id.suffix.hex}\n"
}

# Takes 30 seconds to create: time to try a second command meanwhile.
resource "time_sleep" "wait" {
  create_duration = "30s"
}
