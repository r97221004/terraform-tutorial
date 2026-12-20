#!/bin/bash
# Installs NGINX. Google Cloud runs this as root every time the VM boots.
set -euo pipefail

# On a new VM, Ubuntu's automatic updates may be using apt. Wait up to 5 minutes.
apt-get -o DPkg::Lock::Timeout=300 update
apt-get -o DPkg::Lock::Timeout=300 install -y nginx

echo "<h1>Hello from Terraform</h1>" > /var/www/html/index.html
