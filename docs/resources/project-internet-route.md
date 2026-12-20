# VPC and VM Project: Routing to the Internet

> Look at the routes Google Cloud created for you, replace the default one with your own, and meet a setting that only works when a resource is created.

---

A **route** tells a network where to send traffic: "for these addresses, go this way". For your server to answer someone on the internet, its replies need a route out. Your VPC already has one, created for you. In this chapter you'll replace it with a route you write yourself, so that nothing in the project's network is there by accident, and you can see exactly what it does.

## Before you start

Continue in your `vpc-vm-project` directory, with the VPC and subnet from [the last chapter](project-vpc-subnet.md). If you destroyed them, run `terraform apply` to bring them back. Routes cost nothing.

## Step 1: See what's already there

```bash
gcloud compute routes list --filter="network~nginx-vpc"
```

```text
NAME                              NETWORK    DEST_RANGE   NEXT_HOP                  PRIORITY
default-route-3ab4b6fb31215036    nginx-vpc  0.0.0.0/0    default-internet-gateway  1000
default-route-r-cde73575f8d414ee  nginx-vpc  10.0.0.0/24  nginx-vpc                 0
```

You wrote neither of these. Google Cloud added them:

| Destination | Goes to | Means |
|---|---|---|
| `10.0.0.0/24` | the VPC itself | traffic for the subnet stays inside the network. Every subnet gets one, and you can't delete it |
| `0.0.0.0/0` | the default internet gateway | traffic for **any other address** goes to the internet |

`0.0.0.0/0` matches every address. When several routes match, the most specific one wins, so traffic for `10.0.0.5` still takes the first route.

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
    vm["🖥️ a VM in nginx-public"]
    routes{"🧭 routes of nginx-vpc"}
    local["🟢 another VM<br/>in the subnet"]
    igw["🚪 default internet gateway"]
    net(["🌍 internet"])

    vm --> routes
    routes -->|"10.0.0.0/24"| local
    routes -->|"0.0.0.0/0"| igw
    igw --> net

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    class vm ctrl
    class routes,igw eng
    class local,net tgt
```

The **default internet gateway** is part of every VPC. You don't create it or attach it, unlike on AWS; you only point a route at it.

## Step 2: Turn off the automatic route

`google_compute_network` has an argument for this. In `networking.tf`, add the last line:

```hcl
resource "google_compute_network" "main" {
  name                            = "nginx-vpc"
  description                     = "VPC and VM project. Managed by Terraform."
  auto_create_subnetworks         = false
  delete_default_routes_on_create = true
}
```

```bash
terraform apply
```

```text
  ~ resource "google_compute_network" "main" {
      ~ delete_default_routes_on_create           = false -> true

Apply complete! Resources: 0 added, 1 changed, 0 destroyed.
```

It looks done. Now list the routes again:

```text
NAME                              NETWORK    DEST_RANGE   NEXT_HOP                  PRIORITY
default-route-3ab4b6fb31215036    nginx-vpc  0.0.0.0/0    default-internet-gateway  1000
default-route-r-cde73575f8d414ee  nginx-vpc  10.0.0.0/24  nginx-vpc                 0
```

**The route is still there.** Read the argument's name again: `delete_default_routes_`**`on_create`**. The provider deletes the route right after it creates a VPC, and yours already existed. Terraform recorded the new value, and did nothing else. Another plan would say `No changes`, because the route was never in your configuration, so Terraform doesn't know about it.

For the setting to work, the VPC has to be created again. **`-replace`** asks Terraform for exactly that:

```bash
terraform apply -replace=google_compute_network.main
```

```text
  # google_compute_network.main will be replaced, as requested
  # google_compute_subnetwork.public must be replaced

Plan: 2 to add, 0 to change, 2 to destroy.
```

The subnet goes too, because it can't exist without its VPC. With nothing in the network yet, that's harmless. On a network in use, it would be an outage, so this is a setting to choose on the first day.

Deleting and recreating both takes a minute or two. Then list the routes once more:

```text
NAME                              NETWORK    DEST_RANGE   NEXT_HOP   PRIORITY
default-route-r-b8b59e70531037fe  nginx-vpc  10.0.0.0/24  nginx-vpc  0
```

Only the subnet's own route is left. Nothing in this network can reach the internet now.

## Step 3: Add your own route

At the end of `networking.tf`:

```hcl
resource "google_compute_route" "internet" {
  name             = "nginx-internet"
  description      = "Sends traffic for the internet out. Managed by Terraform."
  network          = google_compute_network.main.id
  dest_range       = "0.0.0.0/0"
  next_hop_gateway = "default-internet-gateway"
}
```

- **`dest_range`** is which addresses the route is for: all of them.
- **`next_hop_gateway`** is where to send them. `default-internet-gateway` is a fixed name, the same in every project.

There's no subnet in this block. A route belongs to the whole VPC and applies to every subnet in it, so there's no route table to associate.

> 📌 A route has no `labels`, but it does have `tags`. They aren't for describing it: they're **network tags**, and a route with `tags` applies only to VMs that have one of them.

```bash
terraform apply
```

```text
Plan: 1 to add, 0 to change, 0 to destroy.

google_compute_route.internet: Creating...
google_compute_route.internet: Creation complete after 13s [id=projects/tf-tutorial-3fa9c1/global/routes/nginx-internet]
```

```bash
gcloud compute routes list --filter="network~nginx-vpc"
```

```text
NAME                              NETWORK    DEST_RANGE   NEXT_HOP                  PRIORITY
nginx-internet                    nginx-vpc  0.0.0.0/0    default-internet-gateway  1000
default-route-r-b8b59e70531037fe  nginx-vpc  10.0.0.0/24  nginx-vpc                 0
```

The way out is back, and this time it's in your code.

## Is the subnet public now?

Not by itself. The route lets traffic **out**. For someone to reach a VM, two more things have to be there: an external IP, which comes with [the VM](project-vm.md), and a [firewall rule](project-custom-firewall.md) that lets them in.

Do you always need to write this route yourself? No. The automatic one does the same job, and usually you can just use it. Turn it off when a network should have no way out, or when every route has to be in code.

## Best practices

- **Check the result, not only the apply.** `Apply complete!` means Terraform did what it planned, not that the network looks the way you expect.
- **Be suspicious of arguments that end in `_on_create`.** On an existing resource, they change nothing but the state.
- **Read the plan before any `-replace`**, for everything that gets replaced along with it.
- **Decide about default routes when you create the VPC**, before anything runs in it.

## Clean up

The next chapter continues from here, and nothing so far costs money. You can leave it, or run `terraform destroy` and `terraform apply` when you come back. A new VPC gets the setting from the start, so you won't need `-replace` again.

---

[← VPC and VM Project: Launching the VPC and Subnet](project-vpc-subnet.md) · [↑ Contents](../../README.md) · [VPC and VM Project: Extracting Common Labels →](project-common-labels.md)
