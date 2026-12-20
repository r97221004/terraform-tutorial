# HCL Syntax

> How HCL is written: blocks, arguments, nested blocks, expressions, templates, types, and comments.

---

[Introduction to HCL](intro-hcl.md) showed what each kind of block is **for**. This chapter is about how they're **written**. HCL looks a bit like JSON, with less punctuation and with expressions built in, and the whole language rests on **three building blocks**. Once you can name each part of a file, any Terraform code you open, from a one-file lab to a thousand-line production module, reads the same way.

## Before you start

This chapter uses only local resources, so it needs no cloud account: a generated name and a file that refers to it, split into the conventional files.

```bash
cd examples/building-blocks/hcl-syntax
terraform init
```

```
hcl-syntax/
├── versions.tf    # terraform { } block: Terraform and provider versions
├── variables.tf   # inputs
├── main.tf        # locals and resources
└── outputs.tf     # outputs
```

## The three building blocks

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
    block["🧱 Block<br/>type · labels · body"]
    arg["🔧 Argument<br/>name = value"]
    nested["📦 Nested block<br/>name { … }"]
    expr["🧮 Expression<br/>the value"]

    block -->|"body holds"| arg
    block -->|"body holds"| nested
    nested -->|"body holds"| arg
    arg -->|"right side is an"| expr

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    class block eng
    class arg,nested ctrl
    class expr tgt
```

Here they are in a real resource from `main.tf`:

```hcl
resource "random_pet" "server" {   # block: type "resource", two labels
  length = 2                       # argument: name = expression

  keepers = local.labels           # argument whose value is a map

  lifecycle {                      # nested block: no "="
    create_before_destroy = true   # argument inside the nested block
  }
}
```

`keepers` tells `random_pet` to generate a new name whenever one of these values changes. `lifecycle` is a block every resource accepts; [Meta-Arguments](../core-language/meta-arguments.md) covers it. For now, only their shape matters.

### 1. Blocks

A **block** is a container with a **type**, zero or more **labels**, and a **body** in braces:

| Part | In the example | Meaning |
|---|---|---|
| Type | `resource` | what kind of block this is |
| Label 1 | `"random_pet"` | for a resource: which kind of thing to create |
| Label 2 | `"server"` | for a resource: your local name for it |
| Body | `{ ... }` | the arguments and nested blocks |

The block type decides how many labels it takes: `resource` and `data` take two, `variable`, `output`, `provider`, and `module` take one, and `terraform` and `locals` take none. [Introduction to HCL](intro-hcl.md) shows what each one is for.

Labels are always plain quoted strings. You can't compute them with expressions.

### 2. Arguments

An **argument** assigns a value to a name: `name = value`. Within one block, each argument name can appear only once, and the provider's documentation lists which ones exist. For example, the [`random_pet` docs](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/pet) list `length`, `keepers`, `prefix`, and `separator`.

Lining up the `=` signs is just style. `terraform fmt` does it for you.

### 3. Nested blocks vs. map arguments: the `=` matters

This is the most common syntax mistake in Terraform. Things that look like "a name followed by braces" can be two different things. `versions.tf` has both, one inside the other:

```hcl
  required_providers {     # NESTED BLOCK: a structured part of the terraform block. No "=".
    local = {              # ARGUMENT: its value is a map. Uses "=".
      source  = "hashicorp/local"
      version = "~> 2.9"
    }
  }
```

You can't tell which is which by guessing. The docs say which names are arguments and which are blocks. Get it wrong and `terraform validate` tells you exactly what happened:

```
Error: Unsupported argument

  on versions.tf line 4, in terraform:
   4:   required_providers = {

An argument named "required_providers" is not expected here. Did you mean to
define a block of type "required_providers"?
```

```
Error: Unsupported block type

  on main.tf line 15, in resource "random_pet" "server":
  15:   keepers {

Blocks of type "keepers" are not expected here. Did you mean to define
argument "keepers"? If so, use the equals sign to assign it a value.
```

The fix is in the message both times: add or remove the `=`.

## Expressions: the right-hand side

Everything to the right of `=` is an **expression**. It can be a literal like `"dev"`, or something Terraform evaluates. You'll see these kinds constantly:

| Kind | Example | Result |
|---|---|---|
| Literal | `"dev"`, `24`, `true`, `null` | itself |
| Reference | `var.environment`, `local.name_prefix`, `random_pet.server.id` | another value in the configuration |
| String template | `"${var.team}-${var.environment}"` | `"ml-platform-dev"` |
| Function call | `upper(var.environment)` | `"DEV"` |
| Operator | `length(local.labels) > 1` | `true` |
| Conditional | `var.env == "prod" ? 3 : 1` | one of two values |
| Collection | `["a", "b"]`, `{ team = "ml" }` | a list, a map |

Part 5 goes deep on [functions, `for` expressions, and conditionals](../core-language/expressions.md). For now, two forms matter most: references and templates.

### References: how one thing points at another

Every value in a configuration has an address you can refer to, with a prefix for each kind of block: `var.environment`, `local.name_prefix`, `random_pet.server.id`, `data.local_file.settings.content`, `module.network.subnet_id`. [Introduction to HCL](intro-hcl.md#how-blocks-refer-to-each-other) lists them all.

### References create the dependency graph

In `main.tf`, the file refers to the name:

```hcl
resource "local_file" "readme" {
  ...
  content = <<-EOT
    This file is managed by Terraform.
    Server:      ${random_pet.server.id}   # ← reference
    ...
  EOT
}
```

That one reference does two jobs. It supplies the value, and it tells Terraform that **the file depends on the name**. Terraform builds a graph from every reference in the configuration:

- On `apply`, the name is generated first, because the file's content needs it.
- On `destroy`, the order reverses: the file goes first, then the name.
- Resources with no references between them are created **in parallel**.

You never write the order down. You can see the graph Terraform builds with `terraform graph`, which prints it in Graphviz format:

```
digraph G {
  rankdir = "RL";
  node [shape = rect, fontname = "sans-serif"];
  "local_file.readme" [label="local_file.readme"];
  "random_pet.server" [label="random_pet.server"];
  "local_file.readme" -> "random_pet.server";
}
```

If you have [Graphviz](https://graphviz.org) installed, turn it into a picture with `terraform graph | dot -Tsvg > graph.svg`. For big configurations the picture gets crowded fast, but for small ones it's a quick way to check what depends on what.

This is why **order in the file doesn't matter**. You could put the file above the name and nothing would change. [Meta-Arguments](../core-language/meta-arguments.md) covers `depends_on`, for the rare dependency that a reference can't express.

### String templates and heredocs

`${ ... }` inside a quoted string inserts an expression's value:

```hcl
  name_prefix = "${var.team}-${var.environment}"
```

For multi-line text, use a **heredoc**. `<<-EOT` strips the common leading indentation, so the text can be indented with the rest of the code:

```hcl
  content = <<-EOT
    This file is managed by Terraform.
    Server:      ${random_pet.server.id}
    Environment: ${upper(var.environment)}
  EOT
```

`EOT` is only a convention; any word works as long as the closing line matches. You'll use heredocs for startup scripts, small config files, and policy documents.

## Types

Every value has a type. You'll declare these on variables in [Variables, Locals & Outputs](../core-language/variables-and-outputs.md):

| Type | Example |
|---|---|
| `string` | `"dev"` |
| `number` | `24`, `0.5` |
| `bool` | `true`, `false` |
| `list(...)` | `["us-central1-a", "us-central1-b"]` (ordered) |
| `set(...)` | like a list, but unordered and without duplicates |
| `map(...)` | `{ team = "ml", env = "dev" }` (keys are strings, values share one type) |
| `object({...})` | `{ name = "l4-pool", gpus = 1 }` (fixed keys, each with its own type) |
| `tuple([...])` | `["nvidia-l4", 1, true]` for `tuple([string, number, bool])` (fixed length, each position with its own type) |
| `any` | any value; Terraform works out the actual type from what's passed in |

`tuple` is to `list` what `object` is to `map`: a fixed shape instead of "many of one type". It's rare in hand-written variables; an `object` with named fields is easier to read. `any` skips type checking for a variable, so mistakes surface later and less clearly. Prefer a real type, and keep `any` for the occasional module input that genuinely accepts different shapes.

Two details trip people up:

- **`null` means "not set".** Assigning `null` to an argument is the same as leaving it out, so the provider's default applies. This is very handy in modules.
- **Terraform converts types automatically when it safely can.** `5 + "3"` is `8`, because `"3"` converts to a number. When conversion fails, you get a clear error instead of a surprise: `tonumber("abc")` fails with `cannot convert "abc" to number`.

## Comments

```hcl
# The idiomatic single-line comment. Use this one.
// Also a single-line comment. Works, but less common.
/* A multi-line comment,
   handy for temporarily disabling a block. */
```

## Try it: `terraform console`

`terraform console` is an interactive prompt where you can evaluate any expression against the current configuration. It's the fastest way to check a function or a reference before you use it. It doesn't change anything.

```bash
terraform console
```

```
> var.environment
"dev"
> local.name_prefix
"ml-platform-dev"
> upper(var.environment)
"DEV"
> merge(local.labels, { owner = "alice" })
{
  "environment" = "dev"
  "owner" = "alice"
  "team" = "ml-platform"
}
> random_pet.server.id
(known after apply)
> exit
```

`random_pet.server.id` shows `(known after apply)` until you've applied, because the console reads real values from state. Run `terraform apply` and ask again. You'll get the generated name.

## Apply it

```bash
terraform plan
```

```
  # local_file.readme will be created
  + resource "local_file" "readme" {
      + content              = (known after apply)
      ...
      + filename             = "./out/ml-platform-dev.txt"
      + id                   = (known after apply)
    }

  # random_pet.server will be created
  + resource "random_pet" "server" {
      + id        = (known after apply)
      + keepers   = {
          + "environment" = "dev"
          + "team"        = "ml-platform"
        }
      + length    = 2
      + separator = "-"
    }

Plan: 2 to add, 0 to change, 0 to destroy.

Changes to Outputs:
  + readme_path = "./out/ml-platform-dev.txt"
  + server_name = (known after apply)
```

Notice which values are known:

- `filename` and `keepers` are known at plan time, because they come from your variables and locals.
- `content` is `(known after apply)`, because it includes the pet name, which doesn't exist until `apply`. One unknown value inside a template makes the whole string unknown.

Apply it, and read the file back:

```bash
terraform apply
cat "$(terraform output -raw readme_path)"
```

```
This file is managed by Terraform.
Server:      national-alien
Environment: DEV
```

The heredoc's indentation was stripped, and both `${ }` templates were filled in.

## Best practices

- **Run `terraform fmt` before every commit.** It ends all arguments about alignment and indentation.
- **Use the conventional file layout** (`versions.tf`, `variables.tf`, `main.tf`, `outputs.tf`), then split `main.tf` by topic once it grows past a screen or two.
- **Name resources for their role, not their type.** Write `local_file.readme`, not `local_file.file`; the type is already in the address.
- **Use snake_case for local names** (`model_weights`, not `modelWeights` or `model-weights`).
- **Let references express order.** Reach for `depends_on` only when there's no attribute to refer to.
- **Check the provider docs for argument vs. block.** When unsure, `terraform validate` tells you in a second.

## Clean up

```bash
terraform destroy
```

Watch the order in the output: the file is destroyed before the name, which is the dependency graph running in reverse.

You can now read any HCL you open. Next, [Terraform Configuration](terraform-configuration.md) looks closely at the first block of most configurations: `terraform`.

---

[← Introduction to HCL](intro-hcl.md) · [↑ Contents](../../README.md) · [Terraform Configuration →](terraform-configuration.md)
