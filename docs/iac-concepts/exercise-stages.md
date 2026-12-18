# Exercise: Exploring Terraform Stages

> Run the Terraform exercise's network for real: init, plan, apply, look at what was built, and destroy it, reading what each stage prints.

---

[Stages of Provisioning Infrastructure](provisioning-stages.md) described plan, apply, and destroy. Now you'll run them, on the network from [Exercise: Creating Infrastructure with Terraform](exercise-terraform.md): one VPC, two subnets, a Cloud Router, and Cloud NAT. You'll see what Terraform plans, watch it create everything in dependency order, find the result in the Console, and remove it all with one command.

All the output below comes from a real run against a sandbox project, `tf-tutorial-3fa9c1`. Your project ID and timings will differ.

> 💸 **Cost.** The same as the manual exercise: with no VMs, next to nothing. The last step deletes everything.

## Before you start

Terraform needs to act as you on Google Cloud. This takes three things, once:

1. **The gcloud CLI.** Install it with the steps in [Connecting to GCP](../state/google-provider.md#1-install-the-gcloud-cli).
2. **Credentials for Terraform.** Sign in twice: once for gcloud, once for the credentials Terraform reads, called **Application Default Credentials** (ADC). Each command opens a browser.

   ```bash
   gcloud auth login                       # for the gcloud CLI
   gcloud auth application-default login   # for Terraform
   ```

   No keys or passwords go in your code. [Credential: who Terraform acts as](../state/google-provider.md#2-credential-who-terraform-acts-as) explains why there are two.
3. **Your project.** Use the one from the manual exercise, and tell both tools about it:

   ```bash
   export TF_VAR_project_id="YOUR_PROJECT_ID"   # read by the configuration's project_id variable
   gcloud config set project "$TF_VAR_project_id"
   ```

Two more checks. The **Compute Engine API** must be on: the manual exercise turned it on, and if you skipped that exercise, turn it on now. It takes a minute, and running it again does no harm:

```bash
gcloud services enable compute.googleapis.com
```

And the network from the [manual exercise](exercise-manual.md#clean-up) must be gone, because this configuration uses the same names:

```bash
gcloud compute networks list   # only "default" should be listed
```

## 1. Plan too early: init first

Go to the configuration and ask for a plan straight away:

```bash
cd examples/iac-concepts/exercise-terraform
terraform plan
```

```text
Error: Required plugins are not installed

The installed provider plugins are not consistent with the packages selected
in the dependency lock file:
  - registry.terraform.io/hashicorp/google: there is no package for registry.terraform.io/hashicorp/google 8.7.0 cached in .terraform/providers

Terraform uses external plugins to integrate with a variety of different
infrastructure services. To download the plugins required for this
configuration, run:
  terraform init
```

Terraform can't plan without the google provider, and it isn't installed yet. The lock file says which version to use, 8.7.0, but nothing has downloaded it. So:

```bash
terraform init
```

```text
Initializing the backend...

Initializing provider plugins...
- Reusing version 8.7.0 of hashicorp/google from the dependency lock file
- Installing hashicorp/google v8.7.0...
- Installed hashicorp/google v8.7.0 (signed by HashiCorp)

Terraform has been successfully initialized!
```

The provider is now in `.terraform/`, as [Terraform's Architecture](terraform-architecture.md#declaring-and-installing-providers) showed. Run `init` once in each new configuration directory, and again whenever you add a provider or change a version constraint.

## 2. Plan: what Terraform would do

```bash
terraform plan
```

The plan lists every resource it would create. Here's one of the five, and the summary at the end:

```text
Terraform used the selected providers to generate the following execution
plan. Resource actions are indicated with the following symbols:
  + create

Terraform will perform the following actions:
...
  # google_compute_subnetwork.private_subnet will be created
  + resource "google_compute_subnetwork" "private_subnet" {
      + creation_timestamp               = (known after apply)
      + gateway_address                  = (known after apply)
      + id                               = (known after apply)
      + ip_cidr_range                    = "10.0.1.0/24"
      + name                             = "private-subnet"
      + network                          = (known after apply)
      + private_ip_google_access         = true
      + project                          = "tf-tutorial-3fa9c1"
      + region                           = "us-central1"
      ...
    }
...
Plan: 5 to add, 0 to change, 0 to destroy.
```

Three things to read in it:

- **`+`**: every resource will be created. Nothing exists yet as far as Terraform knows: its state is empty.
- **The values you wrote**, such as `ip_cidr_range` and `private_ip_google_access`, appear as they'll be set. `project` comes from `TF_VAR_project_id`.
- **`(known after apply)`** marks values only Google Cloud can decide, such as IDs and timestamps. `network` is one of them: it's the VPC's ID, which doesn't exist until the VPC does.

The plan lists resources in alphabetical order, not the order they'll be created in. Terraform works out that order from the references when it applies.

## 3. Apply: build it

```bash
terraform apply
```

Without a saved plan, apply plans again, shows the same plan, and asks:

```text
Plan: 5 to add, 0 to change, 0 to destroy.

Do you want to perform these actions?
  Terraform will perform the actions described above.
  Only 'yes' will be accepted to approve.

  Enter a value: yes
```

Type `yes`. Anything else cancels. Then Terraform creates the network:

```text
google_compute_network.demo_vpc: Creating...
google_compute_network.demo_vpc: Still creating... [00m10s elapsed]
google_compute_network.demo_vpc: Still creating... [00m20s elapsed]
google_compute_network.demo_vpc: Creation complete after 23s [id=projects/tf-tutorial-3fa9c1/global/networks/demo-vpc]
google_compute_subnetwork.public_subnet: Creating...
google_compute_subnetwork.private_subnet: Creating...
google_compute_router.demo_router: Creating...
google_compute_router.demo_router: Creation complete after 4s [id=projects/tf-tutorial-3fa9c1/regions/us-central1/routers/demo-router]
google_compute_subnetwork.public_subnet: Still creating... [00m10s elapsed]
google_compute_subnetwork.private_subnet: Still creating... [00m10s elapsed]
google_compute_subnetwork.private_subnet: Creation complete after 14s [id=projects/tf-tutorial-3fa9c1/regions/us-central1/subnetworks/private-subnet]
google_compute_router_nat.demo_nat: Creating...
google_compute_subnetwork.public_subnet: Creation complete after 15s [id=projects/tf-tutorial-3fa9c1/regions/us-central1/subnetworks/public-subnet]
google_compute_router_nat.demo_nat: Still creating... [00m10s elapsed]
google_compute_router_nat.demo_nat: Creation complete after 17s [id=tf-tutorial-3fa9c1/us-central1/demo-router/demo-nat]

Apply complete! Resources: 5 added, 0 changed, 0 destroyed.
```

Follow the dependency graph from [the Terraform exercise](exercise-terraform.md#terraform-works-out-the-order) through it:

1. **The VPC first**, alone: everything else refers to it.
2. **Both subnets and the router together**, as soon as the VPC is done: they need only the VPC.
3. **The NAT** as soon as the router and the private subnet are done, while the public subnet is still being created.

Each `[id=…]` is the ID Google Cloud gave the object. Terraform has written them to its state, in a new `terraform.tfstate` file in this directory.

## 4. Look at what you built

In the Console, open **VPC networks**: `demo-vpc` is there, with its two subnets, exactly as you built it by hand two chapters ago. Open **Cloud NAT** too: `demo-nat` is running on `demo-router`.

From the command line, gcloud sees the network:

```bash
gcloud compute networks list
```

```text
NAME      SUBNET_MODE  BGP_ROUTING_MODE  IPV4_RANGE  GATEWAY_IPV4  INTERNAL_IPV6_RANGE
default   AUTO         REGIONAL
demo-vpc  CUSTOM       REGIONAL
```

And Terraform can tell you what it manages, from its state:

```bash
terraform state list
```

```text
google_compute_network.demo_vpc
google_compute_router.demo_router
google_compute_router_nat.demo_nat
google_compute_subnetwork.private_subnet
google_compute_subnetwork.public_subnet
```

Five resources, one per block in `vpc.tf`. Notice what's missing: the routes you saw on the Routes tab in the manual exercise. GCP created them with the VPC, so they're real, but no block in `vpc.tf` declares them, so Terraform doesn't manage them and they're not in its state.

## 5. Destroy: remove it all

```bash
terraform destroy
```

Destroy starts by reading every object in the state from the API, to see if anything changed since the apply:

```text
google_compute_network.demo_vpc: Refreshing state... [id=projects/tf-tutorial-3fa9c1/global/networks/demo-vpc]
google_compute_router.demo_router: Refreshing state... [id=projects/tf-tutorial-3fa9c1/regions/us-central1/routers/demo-router]
google_compute_subnetwork.public_subnet: Refreshing state... [id=projects/tf-tutorial-3fa9c1/regions/us-central1/subnetworks/public-subnet]
google_compute_subnetwork.private_subnet: Refreshing state... [id=projects/tf-tutorial-3fa9c1/regions/us-central1/subnetworks/private-subnet]
google_compute_router_nat.demo_nat: Refreshing state... [id=tf-tutorial-3fa9c1/us-central1/demo-router/demo-nat]
```

Then it shows a plan made only of `-`, each attribute going to `null`, and a stronger warning than apply's:

```text
  # google_compute_network.demo_vpc will be destroyed
  - resource "google_compute_network" "demo_vpc" {
      - auto_create_subnetworks                   = false -> null
      - name                                      = "demo-vpc" -> null
      - routing_mode                              = "REGIONAL" -> null
      ...
    }
...
Plan: 0 to add, 0 to change, 5 to destroy.

Do you really want to destroy all resources?
  Terraform will destroy all your managed infrastructure, as shown above.
  There is no undo. Only 'yes' will be accepted to confirm.

  Enter a value: yes
```

**There is no undo.** Read the plan, then type `yes`:

```text
google_compute_subnetwork.public_subnet: Destroying... [id=projects/tf-tutorial-3fa9c1/regions/us-central1/subnetworks/public-subnet]
google_compute_router_nat.demo_nat: Destroying... [id=tf-tutorial-3fa9c1/us-central1/demo-router/demo-nat]
google_compute_router_nat.demo_nat: Destruction complete after 4s
google_compute_router.demo_router: Destroying... [id=projects/tf-tutorial-3fa9c1/regions/us-central1/routers/demo-router]
google_compute_subnetwork.private_subnet: Destroying... [id=projects/tf-tutorial-3fa9c1/regions/us-central1/subnetworks/private-subnet]
google_compute_subnetwork.public_subnet: Destruction complete after 13s
google_compute_router.demo_router: Destruction complete after 12s
google_compute_subnetwork.private_subnet: Destruction complete after 14s
google_compute_network.demo_vpc: Destroying... [id=projects/tf-tutorial-3fa9c1/global/networks/demo-vpc]
google_compute_network.demo_vpc: Destruction complete after 33s

Destroy complete! Resources: 5 destroyed.
```

The same graph, backwards: the NAT and the public subnet first, then the router and the private subnet once the NAT is gone, and the VPC last. Refresh **VPC networks** in the Console: `demo-vpc` is gone, and `terraform state list` now prints nothing.

## What you did

| Stage | Command | What it read | What it changed |
|---|---|---|---|
| Init | `terraform init` | the `terraform` block and the lock file | installed the provider into `.terraform/` |
| Plan | `terraform plan` | the configuration, the empty state | nothing |
| Apply | `terraform apply` | a fresh plan, after your `yes` | created 5 objects, and wrote them to the state |
| Destroy | `terraform destroy` | the state, refreshed from the API | deleted 5 objects, and emptied the state |

Compare it with the manual exercise: five screens and about twenty fields to build the network, and three more pages to delete it in the right order. Here it was two commands to build it, one to remove it, and the order was never your problem.

Destroy was the right tool here, because the whole network was a throwaway. In a real project you'll rarely run it: you change, add, and remove individual resources with `apply`, and keep destroy for environments you mean to remove completely.

That completes Part 2: what Infrastructure as Code is, what it buys you, why Terraform, and how it works inside, including your first real Terraform run. Part 3 takes Terraform's building blocks one at a time, starting with the language you've been reading: [Introduction to HCL](../building-blocks/intro-hcl.md).

## Best practices

- **Authenticate with `gcloud auth application-default login`**, never with a key file in your code.
- **Run `terraform init` first** in every new directory, and again after changing providers.
- **Read the plan before you type `yes`**, and read destroy's plan twice.
- **Don't commit `terraform.tfstate` or `.terraform/`**: this repository's `.gitignore` already excludes them. Part 3 moves state somewhere safer: [a Cloud Storage bucket](../building-blocks/exercise-gcs-backend.md).

## Clean up

`terraform destroy` already removed everything in Google Cloud. To clear the local files too:

```bash
rm -rf .terraform terraform.tfstate terraform.tfstate.backup
```

Keep the project and the credentials: Part 3 uses both.

---

[← Stages of Provisioning Infrastructure](provisioning-stages.md) · [↑ Contents](../../README.md) · [Introduction to HCL →](../building-blocks/intro-hcl.md)
