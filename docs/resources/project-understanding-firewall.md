# VPC and VM Project: Understanding Firewall Rules

> Why your VM can't be reached, what a firewall rule is made of, and how a rule picks the VMs it applies to.

---

Your VM has an external IP, and the last chapter's `curl` still timed out. The reason is the VPC's **firewall**, which checks every connection to and from every VM. This chapter is about how it decides. In the next one, you'll write a rule that lets visitors in.

## Before you start

There's nothing to build here, and you don't need the VM. If it's running and you're taking a break after this, [remove it](project-vm.md#clean-up) so it doesn't cost anything.

## Without rules: out, but not in

You haven't written any firewall rules, and the network has none:

```bash
gcloud compute firewall-rules list --filter="network~nginx-vpc"
```

You only get a hint about output formats, and no rules. But "no rules" doesn't mean "no firewall". Every VPC has two built-in rules that no list shows:

| Direction | Built-in rule | Means |
|---|---|---|
| **Ingress**: connections coming in | deny everything | nobody can connect to your VMs |
| **Egress**: connections going out | allow everything | your VMs can connect to anything |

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
    you(["🌍 your browser"])
    subgraph vpc["🌐 nginx-vpc, no rules of its own"]
        vm["🖥️ nginx-web"]
        other["🖥️ another VM<br/>in the same subnet"]
    end
    net(["📦 the internet,<br/>such as a package server"])

    you -.->|"❌ ingress denied"| vm
    other -.->|"❌ ingress denied"| vm
    vm ==>|"✅ egress allowed"| net

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    class you,other ctrl
    class vm eng
    class net tgt
    style vpc fill:#000000,stroke:#94A3B8,color:#FFFFFF,fillStyle:solid
```

Two things here surprise people:

- **VMs in the same subnet can't reach each other either.** Being neighbors gives them no special access: to the VM being contacted, it's an incoming connection like any other.
- **Replies are always allowed.** The firewall remembers each connection it lets through. When your VM downloads a package, the answer comes back in without a rule. When a visitor is allowed in, the page goes back out the same way.

The first one is easy to doubt, so here's a test. A second VM in this subnet tried two things every few seconds: to ping `nginx-web`'s internal IP, and to load a page from the internet. You don't need to repeat it:

```text
02:55:10 internal=BLOCKED internet=OK
02:55:22 internal=BLOCKED internet=OK
```

With a rule added that allows ping between them, and nothing else changed:

```text
02:56:19 internal=OK internet=OK
02:56:29 internal=OK internet=OK
```

## What a rule says

To let something in, you add a rule. Each one answers the same few questions:

| Question | Terraform argument | Example |
|---|---|---|
| Which network? | `network` | `nginx-vpc` |
| Coming in or going out? | `direction` | `INGRESS`, the default |
| From where? | `source_ranges` or `source_tags` | `0.0.0.0/0`, which is anywhere |
| To which VMs? | `target_tags` | VMs with the tag `web`. Left out: every VM in the network |
| Which traffic? | `allow` | TCP, port 80 |

If several rules match, the one with the lowest **`priority`** number decides. Most projects only have `allow` rules, and then the order doesn't matter: traffic gets in if any rule allows it.

## Network tags: which VMs

A rule belongs to the network, not to a VM. **Network tags** connect the two. A tag is a word you put on a VM, and a rule with that word in `target_tags` applies to it:

```hcl
# On the VM
tags = ["web"]

# On the rule
target_tags = ["web"]
```

They aren't [labels](project-common-labels.md). Labels only describe a resource, while adding a network tag can open a VM to the internet.

Tags also work as a source. Say you add a database VM, tagged `db`, that only the web servers should reach:

```hcl
resource "google_compute_firewall" "db_from_web" {
  name        = "nginx-db-from-web"
  network     = google_compute_network.main.id
  source_tags = ["web"]
  target_tags = ["db"]

  allow {
    protocol = "tcp"
    ports    = ["5432"]
  }
}
```

"VMs tagged `web` may connect to VMs tagged `db`, on port 5432." There's no IP address in it. Add ten more web servers with the tag, and the rule covers them too. This is only an example; the project doesn't have a database.

## If you know AWS

AWS does this job with security groups, and the differences matter:

| | AWS security group | Google Cloud firewall rule |
|---|---|---|
| Belongs to | the instance it's attached to | the whole network; tags pick the VMs |
| Nothing specified | the VPC's default group, whose members can all reach each other | the built-in rules: VMs can't reach each other |
| Can deny | no, only allow | yes, with a `deny` block |

## The `default` network is different

Most projects also have a network called `default`, which Google Cloud created. That one comes with rules:

```bash
gcloud compute firewall-rules list --filter="network:default" \
  --format="table(name,sourceRanges.list():label=FROM,allowed[].map().firewall_rule().list():label=ALLOW)"
```

In words:

| Rule | Allows | From |
|---|---|---|
| `default-allow-internal` | all TCP, UDP, and ping | the network's own VMs |
| `default-allow-icmp` | ping | **anywhere** |
| `default-allow-ssh` | SSH, port 22 | **anywhere** |
| `default-allow-rdp` | Windows Remote Desktop, port 3389 | **anywhere** |

It's convenient, and too open: every VM with an external IP has its SSH port facing the whole internet. In a network you create, nothing is open until you say so, which is one good reason to create your own.

[Networking](../gcp-services/networking.md#firewall-rules) in Part 9 builds a stricter set of rules for a larger network.

## Best practices

- **Open only what's needed**: the right port, from the right source, to the right VMs.
- **Always set a target.** A rule without `target_tags` applies to every VM in the network, including ones added later.
- **Use tags as the source for traffic between your own VMs**, instead of IP addresses that change.
- **Don't run real servers in the `default` network.**

---

[← VPC and VM Project: Launching the VM](project-vm.md) · [↑ Contents](../../README.md) · [VPC and VM Project: Creating Custom Firewall Rules →](project-custom-firewall.md)
