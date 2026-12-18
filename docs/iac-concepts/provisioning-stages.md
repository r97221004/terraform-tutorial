# Stages of Provisioning Infrastructure

> Plan, apply, and destroy: what goes into each stage, what comes out, and how deleting one resource differs from destroying everything.

---

[Terraform's Architecture](terraform-architecture.md) showed **who** does what: core plans and keeps state, and providers call the APIs. This chapter follows the work through time. Terraform provisions and manages infrastructure in three stages: **plan**, **apply**, and **destroy**. Each takes something in, works with the providers, and produces something.

Before any of them, two steps happen once per configuration: you **write** the `.tf` files, and `terraform init` **installs** the providers they declare. Here's what happens inside each stage; [Exercise: Exploring Terraform Stages](exercise-stages.md) then runs them yourself.

```mermaid
---
config:
  look: handDrawn
  theme: default
  themeVariables:
    fontFamily: '"Comic Sans MS", "Comic Sans", "Segoe Print", "Bradley Hand", cursive'
    clusterBkg: '#FAFAFA'
    clusterBorder: '#94A3B8'
    lineColor: '#64748B'
    edgeLabelBackground: '#475569'
  themeCSS: |
    .edgeLabel, .edgeLabel p, .edgeLabel span { color: #FFFFFF !important; }
---
flowchart LR
    subgraph plan["🔍 Plan"]
        direction TB
        pin["🗄️ state<br/>📝 config files"]
        pcore["🛠️ Terraform core"]
        pprov["🔌 providers<br/>read the current state<br/>of real objects"]
        pout["📋 plan"]
        pin -->|"1"| pcore
        pcore <-->|"2"| pprov
        pcore -->|"3"| pout
    end

    subgraph apply["🚀 Apply"]
        direction TB
        ain["📋 plan"]
        acore["🛠️ Terraform core"]
        aprov["🔌 providers<br/>create, change, or delete<br/>real objects"]
        aout["🗄️ state, updated"]
        ain -->|"1"| acore
        acore <-->|"2"| aprov
        acore -->|"3"| aout
    end

    subgraph destroy["🧨 Destroy"]
        direction TB
        din["🗄️ state"]
        dcore["🛠️ Terraform core"]
        dprov["🔌 providers<br/>delete every<br/>real object"]
        dout["🗄️ state, empty"]
        din -->|"1"| dcore
        dcore <-->|"2"| dprov
        dcore -->|"3"| dout
    end

    plan ~~~ apply ~~~ destroy

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    classDef bad fill:#0F172A,stroke:#DC2626,stroke-width:2px,color:#FFFFFF
    class pcore,acore,dcore eng
    class pin,ain,din ctrl
    class pprov,aprov tgt
    class dprov bad
    class pout,aout,dout ctrl
    style plan fill:#000000,stroke:#2563EB,color:#FFFFFF,fillStyle:solid
    style apply fill:#000000,stroke:#16A34A,color:#FFFFFF,fillStyle:solid
    style destroy fill:#000000,stroke:#DC2626,color:#FFFFFF,fillStyle:solid
```

## 1. Plan: decide what to change

| | |
|---|---|
| **Goes in** | your configuration files, and the state from the last run, if there is one |
| **Works with providers to** | read the current settings of every real object the state lists |
| **Comes out** | a plan: every create, update, and delete needed to make the real objects match the configuration |
| **Changes** | nothing in your infrastructure |

1. Core reads the configuration and the state.
2. For each object in the state, the provider reads its current settings from the API. That's how drift shows up: if someone changed an object by hand, the plan sees what it really looks like now, not what the state remembers.
3. Core compares three things: what the configuration wants, what the state recorded, and what actually exists. Anything in the configuration that isn't in the state yet becomes a create; anything that differs becomes an update or a replacement; anything in the state that's gone from the configuration becomes a delete.

Notice what decides a create: the **state**, not the cloud. Terraform knows only the objects its state lists, so if a network named `demo-vpc` already exists but was made by hand, the plan still says to create one, and the apply fails because the name is taken. That's why the [manual exercise](exercise-manual.md#clean-up) had you delete its network before running the Terraform version.

### The four symbols

Every plan uses the same notation. Learn these and you can read any plan:

| Symbol | Meaning | Risk |
|---|---|---|
| `+` | create | Low: something new appears |
| `~` | update in place | Usually low: the resource keeps its identity |
| `-` | destroy | **High**: the resource and its data are gone |
| `-/+` | destroy, then create a replacement | **High**: same address, but a brand-new resource. Data doesn't carry over |

Whether a change is `~` or `-/+` depends on the argument, not on you: some settings can change on a live object, such as a bucket's labels, and some can't, such as its location. The plan marks the argument that forces a replacement with `# forces replacement`. For a bucket holding model weights, `-/+` means deleting the bucket and every object in it, so read every plan before you approve it. [Exercise: Exploring the Most Common CLI Commands](../building-blocks/exercise-cli.md#change-something) shows both on a real bucket.

The plan ends with a one-line summary, like this one for the [Terraform exercise](exercise-terraform.md) network on an empty project:

```text
Plan: 5 to add, 0 to change, 0 to destroy.
```

`terraform plan` doesn't change your infrastructure, so run it as often as you like.

## 2. Apply: make the changes

| | |
|---|---|
| **Goes in** | a plan |
| **Works with providers to** | create, change, or delete real objects, through their APIs |
| **Comes out** | the updated state: what now exists, with IDs and other attributes the APIs returned |
| **Changes** | your infrastructure |

1. Core takes the plan.
2. It walks the dependency graph and asks the providers to make each change, in parallel where it can. [Why Terraform?](why-terraform.md#4-changes-in-parallel) shows the exercise network being created this way.
3. As each change finishes, core records it in the state.

Two details about how apply gets its plan:

- **`terraform apply` on its own makes a fresh plan first.** It shows you the plan and waits for you to type `yes`. That's how you'll usually run it.
- **`terraform apply` with a saved plan file applies exactly that plan**, without asking again. You make the file with `terraform plan -out=…`. If the state has changed since the plan was made, because another apply ran in between, Terraform refuses to apply it, and you plan again. Teams use saved plans so that what was reviewed is exactly what runs: [Exercise: Exploring the Most Common CLI Commands](../building-blocks/exercise-cli.md#save-the-plan-with--out) shows how.

**If an apply fails halfway**, nothing is rolled back. The changes that finished are real, and they're in the state; the one that failed, and anything waiting on it, didn't happen. Fix the cause and run `terraform apply` again: the new plan contains only what's left to do.

## 3. Destroy: remove everything

| | |
|---|---|
| **Goes in** | the state |
| **Works with providers to** | delete every real object the state lists |
| **Comes out** | an empty state |
| **Changes** | your infrastructure: everything this configuration manages is gone |

`terraform destroy` doesn't look at what your configuration wants. It takes every object in the state and deletes it, in the reverse of the dependency order, so nothing is deleted while something else still needs it. Here's the exercise network being destroyed, from a real run:

```text
google_compute_router_nat.demo_nat: Destroying...
google_compute_subnetwork.public_subnet: Destroying...
google_compute_router_nat.demo_nat: Destruction complete after 14s
google_compute_router.demo_router: Destroying...
google_compute_subnetwork.private_subnet: Destroying...
google_compute_subnetwork.public_subnet: Destruction complete after 15s
google_compute_router.demo_router: Destruction complete after 13s
google_compute_subnetwork.private_subnet: Destruction complete after 14s
google_compute_network.demo_vpc: Destroying...
google_compute_network.demo_vpc: Destruction complete after 22s
Destroy complete! Resources: 5 destroyed.
```

The NAT and the public subnet go first, because nothing depends on them. The router and the private subnet follow once the NAT is gone. The VPC goes last, after everything inside it.

Destroy is how you clean up a dev environment at the end of the day, or a whole project when it's finished. It's also the most dangerous command in Terraform: there's no undo, and data in what it deletes, such as the files in a bucket, is gone with it. Like apply, it shows a plan, made of nothing but `-`, and asks you to type `yes`. Read that plan. `terraform plan -destroy` shows the same plan without the prompt, and [`prevent_destroy`](../core-language/meta-arguments.md#prevent_destroy-a-guard-against-deletion) makes Terraform refuse to destroy the resources you mark.

## Deleting one resource vs. destroying everything

Apply can delete things too. The difference is what you're asking for:

| | Remove a resource from the code, then `terraform apply` | `terraform destroy` |
|---|---|---|
| What you're saying | "I don't need this one any more" | "I'm done with all of it" |
| What gets deleted | only the resources you removed | everything in the state |
| The rest | stays, and keeps being managed | gone |
| The configuration | changed: the resource is no longer in it | unchanged: apply it again to rebuild everything |

Use apply for day-to-day changes, deletions included. Keep destroy for tearing down a whole environment.

## Best practices

- **Run `plan` before every `apply`**, and read it, especially anything marked `-` or `-/+`.
- **Save the plan when someone else reviews it**, and apply that file.
- **After a failed apply, fix the cause and apply again**; don't fix the infrastructure by hand.
- **Read the destroy plan before you confirm**, and run destroy only on environments you mean to remove completely.
- **Protect what must never be destroyed** with `prevent_destroy`.

---

[← Terraform's Architecture](terraform-architecture.md) · [↑ Contents](../../README.md) · [Exercise: Exploring Terraform Stages →](exercise-stages.md)
