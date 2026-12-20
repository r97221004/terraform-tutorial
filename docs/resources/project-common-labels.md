# VPC and VM Project: Extracting Common Labels

> Write the labels every resource should carry once, with `locals`, and add a resource's own labels to them with `merge`.

---

**Labels** are key-value pairs on a resource, such as `project = "nginx"`. They let you find everything that belongs together, and see on the bill what each project or team costs. For that to work, every resource needs the same ones.

Nothing you've built so far can have labels: [VPCs, subnets, and routes don't support them](intro-resources.md#some-arguments-are-common-but-not-universal). The VM in the next chapter does, and so does its disk. This chapter gets the labels ready, before there's anything to copy them between.

## Before you start

Continue in your `vpc-vm-project` directory. This chapter creates nothing in Google Cloud.

## The problem: copies

Without any preparation, you'd write the labels on each resource:

```hcl
# On the VM...
labels = {
  project    = "nginx"
  managed-by = "terraform"
}

# ...and again on the disk, and on everything you add later.
labels = {
  project    = "nginx"
  managed-by = "terraform"
}
```

To add a cost center, you'd have to edit every copy. Miss one, and that resource goes missing from your reports.

## Step 1: Write them once

Create `locals.tf`:

```hcl
locals {
  common_labels = {
    project    = "nginx"
    managed-by = "terraform"
  }
}
```

A [local](../building-blocks/intro-hcl.md#locals-values-computed-inside) is a named value inside your configuration, like a variable inside a function's body. Nobody can set it from outside; that's what `variable` is for. You define it in a `locals` block, plural, and use it as `local.common_labels`, singular.

> 📌 Google Cloud only allows **lowercase** letters, digits, `-`, and `_` in labels. A key like `CostCenter`, common on AWS, is an error here. Write `cost-center`.

`terraform console` shows what an expression gives, without changing anything. Start it:

```bash
terraform console
```

Type the name of the local:

```text
> local.common_labels
{
  "managed-by" = "terraform"
  "project" = "nginx"
}
```

## Step 2: Add a resource's own labels

Some labels belong to one resource only, such as the role of a VM. **`merge`**, a function built into Terraform, combines maps into one. Still in the console:

```text
> merge(local.common_labels, { role = "web-server" })
{
  "managed-by" = "terraform"
  "project" = "nginx"
  "role" = "web-server"
}
```

If both maps have the same key, **the last one wins**:

```text
> merge(local.common_labels, { project = "other" })
{
  "managed-by" = "terraform"
  "project" = "other"
}
```

So put the common labels first, and a resource can override one when it has a reason to. Type `exit` to leave the console.

In the next chapter, the VM's labels will be exactly this:

```hcl
labels = merge(local.common_labels, { role = "web-server" })
```

## Step 3: Change them in one place

Add a cost center to `locals.tf`:

```hcl
locals {
  common_labels = {
    project     = "nginx"
    managed-by  = "terraform"
    cost-center = "1234"
  }
}
```

The console reads your files when it starts, so open it again with `terraform console`. The new label is there, without touching the `merge`:

```text
> merge(local.common_labels, { role = "web-server" })
{
  "cost-center" = "1234"
  "managed-by" = "terraform"
  "project" = "nginx"
  "role" = "web-server"
}
```

Every resource that uses `local.common_labels` would get it on the next apply. The project doesn't need a cost center, so leave the console and take the line out again.

## Step 4: Check that nothing changed

```bash
terraform plan
```

```text
No changes. Your infrastructure matches the configuration.
```

A local is only a name inside your code, so adding one changes nothing in Google Cloud. The same check is useful whenever you reorganize code that's already in use: if you only meant to tidy up, the plan should say `No changes`. If it doesn't, you changed more than you meant to.

## The other way: `default_labels`

The google provider can also add labels by itself. This is only to compare; don't add it to the project:

```hcl
provider "google" {
  project = var.project_id
  region  = var.region

  default_labels = local.common_labels
}
```

Every resource from this provider that supports labels then gets them, with nothing to write on each one.

| | `local` and `merge` | `default_labels` |
|---|---|---|
| You write | `labels = …` on each resource | one argument on the provider |
| Can you forget one? | yes | no |
| Where you see a resource's labels | in its own block | partly in the provider |

For labels that belong on everything, `default_labels` is the better choice, and most later chapters use it. This project uses `local` and `merge`, so you can see the labels arrive on each resource, and because locals are useful for far more than labels.

## Best practices

- **Write a value once.** When you're about to paste the same thing a second time, make it a local.
- **Put the common map first in `merge`**, so a resource's own labels win.
- **Agree on a few label keys**, such as `project`, `team`, and `environment`, and use the same spelling everywhere.
- **After reorganizing code, run a plan and expect `No changes`.**

## Clean up

Nothing was created in this chapter. The next one continues with the same directory.

---

[← VPC and VM Project: Routing to the Internet](project-internet-route.md) · [↑ Contents](../../README.md) · [VPC and VM Project: Launching the VM →](project-vm.md)
