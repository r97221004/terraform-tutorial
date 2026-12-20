# Installing Terraform

> Install Terraform, the one tool this guide is about.

---

This guide uses Google Cloud from Part 2 on, so Part 1 gets two things ready before you start: Terraform, in this chapter, and your Google Cloud account, in [Setting Up Google Cloud](gcp-setup.md). You'll learn what Terraform is and why it works the way it does in Part 2; here, you only install it.

Commands assume Ubuntu, Debian, or WSL2. On macOS, follow the linked official instructions; everything after installation is the same.

## Install Terraform

Install from HashiCorp's apt repository rather than a random binary. That way `apt upgrade` keeps it current, and the package is signature-checked:

```bash
# 1. Install the tools the next steps need
sudo apt-get update
sudo apt-get install -y gnupg software-properties-common curl

# 2. Download HashiCorp's GPG key, used to verify the packages
curl -fsSL https://apt.releases.hashicorp.com/gpg \
  | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg

# 3. Add HashiCorp's official apt repository
echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(. /etc/os-release && echo "$VERSION_CODENAME") main" \
  | sudo tee /etc/apt/sources.list.d/hashicorp.list

# 4. Refresh the package list so apt sees the new repository
sudo apt-get update

# 5. Install Terraform
sudo apt-get install -y terraform

# 6. Check the version
terraform version   # Terraform v1.11.0 or newer
```

On macOS: `brew tap hashicorp/tap && brew install hashicorp/tap/terraform`. Other platforms: [Install Terraform](https://developer.hashicorp.com/terraform/install).

Optionally, turn on tab completion for subcommands:

```bash
terraform -install-autocomplete   # then open a new shell
```

> 📌 **This guide targets Terraform 1.11+** (see the badge on the [README](../../README.md)). Each example declares its minimum with `required_version`: `">= 1.10"` for most, `">= 1.11"` for the [Secret Manager](../gcp-foundations/secrets.md) example, which uses write-only arguments. An older binary fails immediately with a clear error instead of misbehaving halfway through.

## Verify

```bash
terraform version   # Terraform v1.11.0 or newer
```

If that prints a version, Terraform is ready. The first `terraform init` in each example downloads the providers it needs, so you also need internet access.

## Best practices

- **Install from the official repository** (or Homebrew on macOS), not from a copied binary.
- **Pin your Terraform version** with `required_version` in every configuration, so teammates and CI run the same major behavior.

---

[↑ Contents](../../README.md) · [Setting Up Google Cloud →](gcp-setup.md)
