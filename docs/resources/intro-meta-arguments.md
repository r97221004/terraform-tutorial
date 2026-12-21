# Introduction to Meta-Arguments

> The arguments Terraform itself defines, which work on every resource: what each one is for, and a closer look at the `lifecycle` settings that control replacing and destroying.

---

Most arguments belong to a resource type: only a VM has a `machine_type`. **Meta-arguments** belong to Terraform itself. They work on every resource type, and they don't describe the object; they tell Terraform **how to handle it**.

| Meta-argument | What it's for |
|---|---|
| `depends_on` | wait for another resource that no reference mentions |
| `count`, `for_each` | create several objects from one block |
| `provider` | use a provider configuration other than the default |
| `lifecycle` | change how Terraform replaces, destroys, or updates the object |

You've already used `provider`, in [Exercise: Working with Providers](../building-blocks/exercise-providers.md#2-two-configurations-of-one-provider), and met `depends_on`, in [Resource Dependencies](resource-dependencies.md#explicit-dependencies-depends_on). This chapter is a first look at the others. [Meta-Arguments](../core-language/meta-arguments.md) in Part 6 covers them all in depth.

## Before you start

The example uses **`terraform_data`**, a resource built into Terraform that creates nothing real: each block stands in for a VM, a bucket, or a database, so the example runs on your own machine and costs nothing. It has two arguments of its own:

- **`input`** holds any value you give it, here a name, so each stand-in has something to show.
- **`triggers_replace`**: change its value, and Terraform replaces the resource.

```bash
cd examples/resources/intro-meta-arguments
terraform init
terraform apply
```

## `count` and `for_each`: several from one block

From [`main.tf`](../../examples/resources/intro-meta-arguments/main.tf):

```hcl
# count: identical copies, numbered from 0.
resource "terraform_data" "worker" {
  count = 2

  input = "worker-${count.index}"
}

# for_each: one copy per entry, each with its own settings.
resource "terraform_data" "bucket" {
  for_each = {
    assets = "STANDARD"
    logs   = "NEARLINE"
  }

  input = "${each.key} uses ${each.value}"
}
```

Two blocks, four objects, each with its own address:

```bash
terraform state list
```

```text
terraform_data.bucket["assets"]
terraform_data.bucket["logs"]
terraform_data.database
terraform_data.server
terraform_data.worker[0]
terraform_data.worker[1]
```

- **`count`** makes a number of copies that are nearly the same.
- **`for_each`** makes one per entry of a map or set. The copies share a type, but each can have its own settings, such as the storage class here.

## `create_before_destroy`: no gap while replacing

Some changes are made in place, such as a VM's labels. Others can't be: a VM can't switch to a different boot image, so Terraform **replaces** it. By default it destroys the old one first, and until the new one is ready, you have neither.

In `main.tf`, `terraform_data.server` behaves like that VM. Change its `ubuntu-22.04` to `ubuntu-24.04`, and apply:

```bash
terraform apply
```

The lines that matter, without the IDs:

```text
-/+ resource "terraform_data" "server" {

terraform_data.server: Destroying...
terraform_data.server: Destruction complete after 0s
terraform_data.server: Creating...
terraform_data.server: Creation complete after 0s
```

Now reverse the order. Add a `lifecycle` block, and change the image again:

```hcl
resource "terraform_data" "server" {
  triggers_replace = "ubuntu-26.04"

  lifecycle {
    create_before_destroy = true
  }
}
```

```bash
terraform apply
```

```text
+/- resource "terraform_data" "server" {

terraform_data.server: Creating...
terraform_data.server: Creation complete after 0s
terraform_data.server (deposed object f2ad2e4b): Destroying...
terraform_data.server: Destruction complete after 0s
```

The symbol changed from `-/+` to `+/-`, and the new object exists before the old one goes. For a moment there are two, so on Google Cloud they can't share a name: [Part 6](../core-language/meta-arguments.md#create_before_destroy-replace-without-a-gap) shows how to handle that.

## `prevent_destroy`: a guard, while it's there

For something you can't afford to lose, such as a production database, tell Terraform to refuse:

```hcl
resource "terraform_data" "database" {
  lifecycle {
    prevent_destroy = true
  }
}
```

```bash
terraform destroy
```

```text
Error: Instance cannot be destroyed

  on main.tf line 32:
  32: resource "terraform_data" "database" {

Resource terraform_data.database has lifecycle.prevent_destroy set, but the
plan calls for this resource to be destroyed. To avoid this error and
continue with the plan, either disable lifecycle.prevent_destroy or reduce
the scope of the plan using the -target option.
```

Nothing was destroyed, not even the unprotected resources: the whole plan fails.

**The guard only works while it's in your code.** Terraform doesn't remember that it was ever there. Remove the setting, and the next destroy goes ahead. Deleting the whole `database` block removes the setting with it. See for yourself: delete the block from `main.tf`, and run a plan, which changes nothing:

```bash
terraform plan
```

```text
  # terraform_data.database will be destroyed
  # (because terraform_data.database is not in configuration)
```

No error this time: an apply would destroy the database. Put the block back before you go on.

`prevent_destroy` also does nothing about someone deleting the object in the Console. It guards against mistakes in Terraform, nothing more.

## `ignore_changes`: leave an argument alone

Normally, when something outside Terraform changes a setting your code manages, the next apply puts it back. Sometimes you don't want that. Say your team adds SSH keys to a VM's metadata with `gcloud`. Without this block, every apply would remove them:

```hcl
resource "google_compute_instance" "web" {
  ...

  lifecycle {
    # The team adds SSH keys with gcloud; don't remove them.
    ignore_changes = [metadata["ssh-keys"]]
  }
}
```

The list holds the arguments to leave alone. It works both ways: Terraform also ignores your own later changes to them in the code.

## The rest of `lifecycle`

- **`replace_triggered_by`** replaces the resource when another one changes, as [Resource Dependencies](resource-dependencies.md#replace-one-resource-when-another-changes) mentioned.
- **`precondition` and `postcondition`** check that something is true before or after Terraform handles the resource, and stop with your own error message if it isn't. [Part 6](../core-language/meta-arguments.md#precondition-and-postcondition-assumptions-checked) covers them.

Data sources accept meta-arguments too, but of the `lifecycle` settings they take only these two conditions: Terraform never creates or destroys what a data source reads.

## Best practices

- **Use `prevent_destroy` on anything that holds data**, and treat removing it as a change worth reviewing.
- **Keep `ignore_changes` short**, with a comment saying who changes the value instead. The code should describe everything else.
- **Leave the defaults alone** unless you have a reason. Most resources need no meta-arguments at all.

## Clean up

The guard has to go first. In `main.tf`, change `prevent_destroy` to `false`, then:

```bash
terraform destroy
```

```text
Destroy complete! Resources: 6 destroyed.
```

Put `main.tf` back, and remove the working files:

```bash
git checkout main.tf
rm -rf .terraform terraform.tfstate terraform.tfstate.backup
```

---

[← Resource Dependencies](resource-dependencies.md) · [↑ Contents](../../README.md) · [VPC and VM Project: Overview →](project-overview.md)
