# A module is a directory of .tf files. This one holds no resources:
# it's just enough for the module block in ../../main.tf to use.

terraform {
  required_version = ">= 1.10"
}
