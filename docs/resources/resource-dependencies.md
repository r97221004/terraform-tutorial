# Resource Dependencies

> How Terraform decides what to create in parallel and what to create in order, what happens when a resource fails, and how to state a dependency it can't see.

---

Some resources need others to exist first: a VM can't join a network that isn't there. Others have nothing to do with each other and can be created at the same time. You don't write this order down. Terraform works it out from your code, and gets it right nearly every time. This chapter shows how, and what to do for the rare case it misses.

## Before you start

```bash
cd examples/resources/resource-dependencies
terraform init
```

The example runs on your own machine and costs nothing. Its resources are stand-ins: each is a `terraform_data`, a resource built into Terraform that creates nothing real. Here, each one runs `sleep` for a few seconds, so you can watch the order.

## Parallel or in order

Picture a small application: a web server and a database in a VPC, a service account for the web server, and a storage bucket.

```mermaid
---
config:
  look: handDrawn
  theme: default
  themeVariables:
    fontFamily: '"Comic Sans MS", "Comic Sans", "Segoe Print", "Bradley Hand", cursive'
    lineColor: '#64748B'
    edgeLabelBackground: '#475569'
  themeCSS: |
    .edgeLabel, .edgeLabel p, .edgeLabel span { color: #FFFFFF !important; }
---
flowchart LR
    start(["🛠️ terraform apply"])
    bucket["🪣 bucket"]
    vpc["🌐 VPC"]
    sa["🔐 service account"]
    db["🗄️ database"]
    web["🖥️ web server"]

    start --> bucket
    start --> vpc
    start --> sa
    vpc ==>|"first the VPC"| db
    vpc ==>|"first the VPC"| web
    sa ==>|"first its account"| web

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    class start ctrl
    class bucket,vpc,sa eng
    class db,web tgt
```

- **The bucket, the VPC, and the service account** don't need each other, so Terraform creates them at the same time.
- **The database and the web server** both need the VPC, so they wait for it. They don't need each other, so they're then created in parallel.

The VPC is **upstream** of the database and the web server; they're **downstream** of it.

## Implicit dependencies: references

Terraform knows the web server needs the VPC because its code **refers** to the VPC. From [`main.tf`](../../examples/resources/resource-dependencies/main.tf):

```hcl
resource "terraform_data" "web_server" {
  input = [terraform_data.vpc.id, terraform_data.service_account.id]

  provisioner "local-exec" {
    command = "sleep 2"
  }
}
```

`input` mentions two other resources, and that's all it takes. (The `provisioner` block only runs the `sleep`; ignore it for now.) On Google Cloud, the same thing happens whenever one resource uses another's attribute, such as a VM with `subnetwork = google_compute_subnetwork.app.id`. This is an **implicit dependency**, and almost every dependency you write will be one.

Run it and watch the order:

```bash
terraform apply
```

Without the IDs and the lines about `local-exec`:

```text
terraform_data.vpc: Creating...
terraform_data.bucket: Creating...
terraform_data.service_account: Creating...
terraform_data.service_account: Creation complete after 1s
terraform_data.bucket: Creation complete after 1s
terraform_data.vpc: Creation complete after 3s
terraform_data.database: Creating...
terraform_data.web_server: Creating...
terraform_data.web_server: Creation complete after 2s
terraform_data.database: Creation complete after 2s
```

Three start together. The web server's service account is ready after one second, but the web server still waits for the VPC. `terraform destroy` goes the other way: the database and the web server first, then what they needed.

References can also link things that don't look related. A bucket and a service account are independent, until you grant the account access to that bucket: the grant refers to both, so it waits for both.

## When something fails

If an upstream resource fails, Terraform doesn't attempt anything downstream of it. Try it. Destroy what you have, and in `main.tf`, change the VPC's `sleep 3` to `exit 1`, so that creating it fails:

```bash
terraform destroy
terraform apply
```

The end of the output:

```text
terraform_data.bucket: Creation complete after 1s
terraform_data.service_account: Creation complete after 1s

Error: local-exec provisioner error

  with terraform_data.vpc,
  on main.tf line 5, in resource "terraform_data" "vpc":
   5:   provisioner "local-exec" {

Error running command 'exit 1': exit status 1. Output:
```

The database and the web server never appear: without a VPC, there's nowhere to put them. The bucket and the service account don't depend on the VPC, so they were created, and **they stay**. Terraform doesn't roll back what worked.

To recover, fix the cause and apply again. Change `exit 1` back to `sleep 3`:

```bash
terraform apply
```

```text
  # terraform_data.vpc is tainted, so must be replaced

Plan: 3 to add, 0 to change, 1 to destroy.
```

Terraform keeps the two finished resources and does only what's left. **Tainted** means the VPC was created but didn't finish properly, so Terraform replaces it rather than trust it.

## Explicit dependencies: `depends_on`

Sometimes one resource needs another, but nothing in its code refers to it. A Cloud SQL database with a private IP is a real example. It needs a **private connection** between your VPC and Google's network, or it can't be created. But the database's arguments only mention the VPC. (The VPC and the connection are resources of their own, not shown here.)

```hcl
resource "google_sql_database_instance" "db" {
  name             = "app-db"
  region           = "us-central1"
  database_version = "POSTGRES_17"

  settings {
    tier = "db-f1-micro"

    ip_configuration {
      ipv4_enabled    = false
      private_network = google_compute_network.vpc.id
    }
  }

  # Nothing above refers to the connection, but the instance can't get a
  # private IP until it exists.
  depends_on = [google_service_networking_connection.private_access]
}
```

Without the last line, Terraform wouldn't wait for the connection, and creating the database could fail. **`depends_on`** adds the missing arrow: an **explicit dependency**.

Use it only when there's no attribute to refer to. A reference says why one resource needs another; `depends_on` doesn't, so leave a comment. [Meta-Arguments](../core-language/meta-arguments.md#depends_on) in Part 5 covers its side effects.

## Replace one resource when another changes

A dependency sets the order. It doesn't mean that changing one resource replaces the other. When you do want that, use **`replace_triggered_by`**, inside a `lifecycle` block:

```hcl
resource "google_compute_instance" "web" {
  ...

  lifecycle {
    replace_triggered_by = [google_storage_bucket_object.config]
  }
}
```

Suppose this VM downloads its configuration file once, when it's first created. Uploading a new file changes nothing about the VM, so Terraform would leave it running with the old one. With this line, any change to the file also replaces the VM, and the plan names `replace_triggered_by` as the reason.

The setting goes on the resource that gets **replaced**, and lists the resources to **watch**. You won't need it often.

## Best practices

- **Refer to attributes instead of typing values.** `network = google_compute_network.vpc.id` creates the dependency; `network = "app-vpc"` is the same network, but Terraform doesn't know to wait for it.
- **Use `depends_on` only when no reference is possible**, and say why in a comment.
- **After a failed apply, fix the cause and apply again.** Don't delete what was created: Terraform continues from where it stopped.

## Clean up

```bash
terraform destroy
rm -rf .terraform terraform.tfstate terraform.tfstate.backup
```

If you changed `main.tf`, put it back with `git checkout main.tf`.

---

[← Introduction to Resources](intro-resources.md) · [↑ Contents](../../README.md) · [Introduction to Meta-Arguments →](intro-meta-arguments.md)
