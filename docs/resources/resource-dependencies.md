# Resource Dependencies

> How Terraform decides what to create in parallel and what to create in order, what happens when a resource fails, and how to state a dependency it can't see.

---

Some resources need others to exist first: a VM can't join a network that isn't there. Others have nothing to do with each other and can be created at the same time. You don't write this order down. Terraform works it out from your code, and gets it right nearly every time. This chapter explains how, and what to do for the rare case it misses. There's nothing to run here: the [VPC and VM project](project-overview.md) that follows puts each idea to work on real resources.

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

The VPC is **upstream** of the database and the web server; they're **downstream** of it. `terraform destroy` walks the same arrows backwards: the database and the web server go first, the VPC last.

## Implicit dependencies: references

Terraform knows the web server needs the VPC because its code **refers** to the subnet, and the subnet's code refers to the VPC:

```hcl
resource "google_compute_instance" "web" {
  name         = "web"
  machine_type = "e2-micro"
  zone         = "us-central1-a"

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.app.id
  }

  service_account {
    email  = google_service_account.web.email
    scopes = ["cloud-platform"]
  }
}
```

Two arguments mention other resources: `subnetwork` and `email`. That's all it takes. The VM can't be created until Terraform knows the subnet's ID and the account's email, and it can only know them once those resources exist, so it waits for both. Dependencies chain, too: the VM waits for the subnet, which waits for the VPC. This is an **implicit dependency**, and almost every dependency you write will be one.

You've already watched one at work. In [Why Terraform?](../iac-concepts/why-terraform.md#4-changes-in-parallel), the exercise network's apply created the VPC first, then started the router and both subnets together, because each refers to the VPC. The first lines of that run:

```text
google_compute_network.demo_vpc: Creating...
google_compute_network.demo_vpc: Creation complete after 23s
google_compute_router.demo_router: Creating...
google_compute_subnetwork.public_subnet: Creating...
google_compute_subnetwork.private_subnet: Creating...
```

References can also link things that don't look related. A bucket and a service account are independent, until you grant the account access to that bucket: the grant refers to both, so it waits for both.

## When something fails

If an upstream resource fails, Terraform doesn't attempt anything downstream of it. Say creating the VPC fails in the example above:

- **The database and the web server are never attempted.** Without a VPC, there's nowhere to put them.
- **The bucket and the service account are created anyway**, because they don't depend on the VPC, and **they stay**. Terraform doesn't roll back what worked.

To recover, fix the cause and run `terraform apply` again. The new plan contains only what's left: the VPC, the database, and the web server. If the VPC was created but didn't finish properly, the plan marks it **tainted**, and replaces it rather than trust it.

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

Use it only when there's no attribute to refer to. A reference says why one resource needs another; `depends_on` doesn't, so leave a comment. [Meta-Arguments](../core-language/meta-arguments.md#depends_on) in Part 6 covers its side effects.

## Replace one resource when another changes

A dependency sets the order. It doesn't mean that changing one resource replaces the other. For the rare case where you want that, such as a VM that reads a configuration file only when it's first created, there's **`replace_triggered_by`**: any change to the resources it lists replaces this one. [Meta-Arguments](../core-language/meta-arguments.md#replace_triggered_by-replace-when-something-else-changes) in Part 6 shows it on a real VM.

## Best practices

- **Refer to attributes instead of typing values.** `network = google_compute_network.vpc.id` creates the dependency; `network = "app-vpc"` is the same network, but Terraform doesn't know to wait for it.
- **Use `depends_on` only when no reference is possible**, and say why in a comment.
- **After a failed apply, fix the cause and apply again.** Don't delete what was created: Terraform continues from where it stopped.

---

[← Introduction to Resources](intro-resources.md) · [↑ Contents](../../README.md) · [Introduction to Meta-Arguments →](intro-meta-arguments.md)
