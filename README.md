# Day 11 — Terraform Conditionals, Locals & Environment-Aware Infrastructure

## What This Day Is About

Day 11 focuses on one of the most powerful ideas in Terraform: **making your infrastructure smart**.
Instead of hardcoding values like instance sizes or monitoring settings, you write logic that
automatically picks the right configuration based on the environment (dev, staging, production).

Five progressively deeper exercises build on each other:

| Folder | Concept |
|---|---|
| `01-locals-conditionals` | Using `locals` as a single place for all conditional logic |
| `02-conditional-resources` | Creating or skipping AWS resources based on a flag |
| `03-safe-outputs` | Safely outputting values that may or may not exist |
| `04-environment-aware` | A full reusable module driven by one `environment` variable |
| `05-conditional-datasource` | Choosing between creating new infrastructure vs looking up existing |

---

## Beginner Glossary

Before diving in, here are the key terms used throughout:

- **Variable** — an input you pass into Terraform, like a function argument. e.g. `environment = "dev"`
- **Local** — a computed value inside Terraform, like a variable you calculate yourself. e.g. `is_production = var.environment == "production"`
- **Resource** — a real AWS thing Terraform creates. e.g. an EC2 instance, a security group
- **Data source** — a way to *look up* something that already exists in AWS, without creating it
- **Output** — a value Terraform prints after apply, like a URL or an ID
- **Module** — a reusable folder of Terraform files you can call like a function
- **`count`** — a meta-argument that tells Terraform how many copies of a resource to make. `count = 0` means "don't create it"
- **Ternary expression** — a one-line if/else: `condition ? value_if_true : value_if_false`
- **State file** — a JSON file Terraform uses to remember what it has already created in AWS
- **`terraform plan`** — shows what Terraform *would* do, without actually doing it
- **`terraform apply`** — actually creates/updates/deletes resources in AWS
- **`terraform destroy`** — deletes everything Terraform created
- **`terraform output`** — reads a specific output value from the state file

---

## 01 — Locals & Conditionals

**Folder:** `01-locals-conditionals/`

### The Concept

The `locals` block is like a scratchpad where you do all your conditional thinking *once*.
Every resource then reads from locals instead of repeating the same logic everywhere.

```
environment = "dev"       →  t2.micro,  min=1, max=3,  backup=7 days
environment = "production" →  t2.medium, min=3, max=10, backup=30 days
```

### How It Works

```hcl
locals {
  is_production = var.environment == "production"

  instance_type        = local.is_production ? "t2.medium" : "t2.micro"
  min_cluster_size     = local.is_production ? 3 : 1
  max_cluster_size     = local.is_production ? 10 : 3
  backup_retention_days = local.is_production ? 30 : 7
  cost_center          = local.is_production ? "cc-prod-001" : "cc-dev-001"
}
```

`local.is_production` is computed once. Everything else reads from it.
If you ever need to change the logic, you change it in one place.

### Tests Run

**Test 1 — dev environment**
```bash
terraform plan -var="environment=dev"
```
![dev plan](images/01-terraform%20plan%20-var=environment=dev.png)

Result: `resolved_instance_type = t2.micro`, `min = 1`, `max = 3`

**Test 2 — production environment**
```bash
terraform plan -var="environment=production"
```
![production plan](images/01-terraform%20plan%20-var=environment=production.png)

Result: `resolved_instance_type = t2.medium`, `min = 3`, `max = 10`

The same code, one variable changed completely different infrastructure planned.

---

## 02 — Conditional Resources

**Folder:** `02-conditional-resources/`

### The Concept

Sometimes you want a resource to exist in production but *not* in dev.
Terraform's `count` meta-argument makes this possible:

```hcl
resource "aws_cloudwatch_metric_alarm" "high_cpu" {
  count = var.enable_detailed_monitoring ? 1 : 0
  ...
}
```

- `count = 1` → Terraform creates the resource
- `count = 0` → Terraform skips it entirely, no cost, no side effects

### What Gets Created

Always created:
- Launch Template
- Auto Scaling Group (ASG)

Only created when `enable_detailed_monitoring = true`:
- CloudWatch CPU alarm (`high_cpu`)
- CloudWatch scale-out alarm (`scale_out_alarm`)

### Tests Run

**Test 1 — monitoring OFF**
```bash
terraform plan -var="enable_detailed_monitoring=false"
```
![monitoring off](images/02-terraform%20plan%20-var=enable_detailed_monitoring=false.png)

Result: 0 CloudWatch alarms planned. Only the ASG and launch template appear.

**Test 2 — monitoring ON**
```bash
terraform plan -var="enable_detailed_monitoring=true"
```
![monitoring on](images/02-terraform%20plan%20-var=enable_detailed_monitoring=true.png)

Result: 2 CloudWatch alarms added to the plan. Same code, one flag flipped.

---

## 03 — Safe Outputs

**Folder:** `03-safe-outputs/`

### The Concept

When a resource uses `count`, it may or may not exist. If you try to output its value
without a guard, Terraform will throw an index error. Safe outputs use the same ternary
pattern to return a meaningful value either way:

```hcl
output "alarm_arn" {
  value = var.enable_monitoring ? aws_cloudwatch_metric_alarm.high_cpu[0].arn : ""
}
```

The `[0]` is needed because `count` resources are treated as a list.
Without the guard, accessing `[0]` on an empty list crashes.

> **Note:** Terraform does not write `null` outputs to the state file, so querying
> `terraform output alarm_arn` would return "Output not found" instead of null.
> Using an empty string `""` as the fallback ensures the output is always written to state.

### Tests Run

**Test 1 — monitoring disabled**
```bash
terraform apply -var="enable_monitoring=false"
terraform output alarm_arn
```
![apply monitoring false](images/03-terraform%20apply%20-var=enable_monitoring=false.png)
![output alarm_arn empty](images/03-terraform%20output%20alarm_arn1.png)

Result: `alarm_arn = ""` — output exists in state, no error.

**Test 2 — monitoring enabled**
```bash
terraform apply -var="enable_monitoring=true"
terraform output alarm_arn
```
![apply monitoring true](images/03-terraform%20apply%20-var=enable_monitoring=true.png)
![output alarm_arn real arn](images/03-terraform%20output%20alarm_arn2.png)

Result: `alarm_arn = "arn:aws:cloudwatch:..."`; a real ARN returned.

---

## 04 — Environment-Aware Module

**Folder:** `04-environment-aware/`

### The Concept

This is where everything comes together. A single reusable module accepts one variable —
`environment` and internally resolves every configuration decision using locals.

```
live/
  dev/main.tf         → calls module with environment = "dev"
  production/main.tf  → calls module with environment = "production"
modules/
  webserver-cluster/  → the module (main.tf, variables.tf, outputs.tf)
```

The caller only needs two lines of environment-specific config:

```hcl
module "webserver_cluster" {
  source       = "../../modules/webserver-cluster"
  environment  = "dev"        # ← change this one word for a completely different stack
  cluster_name = "webservers-dev"
}
```

### What the Module Decides Internally

| Setting | dev | staging | production |
|---|---|---|---|
| Instance type | t2.micro | t2.micro | t2.medium |
| Min instances | 1 | 2 | 3 |
| Max instances | 3 | 5 | 10 |
| CloudWatch alarm | ❌ | ✅ | ✅ |
| Autoscaling policy | ❌ | ❌ | ✅ |
| Backup retention | 7 days | 14 days | 30 days |
| Cost center tag | cc-dev-001 | cc-stg-001 | cc-prod-001 |

### Input Validation

The `environment` variable has a built-in validation rule:

```hcl
validation {
  condition     = contains(["dev", "staging", "production"], var.environment)
  error_message = "Environment must be dev, staging, or production. Got: ${var.environment}"
}
```

If you pass anything else, Terraform stops immediately with a clear error, before
touching any real infrastructure.

### Tests Run

**Test 1 — dev plan**
```bash
cd live/dev
terraform plan
```
![dev plan](images/04-dev-terraform%20plan.png)

Result: t2.micro, min=1, max=3, no CloudWatch alarm, no autoscaling policy.

**Test 2 — production plan**
```bash
cd live/production
terraform plan
```
![production plan](images/04-production-terraform%20plan.png)

Result: t2.medium, min=3, max=10, CloudWatch alarm included, autoscaling policy included.

**Test 3 — validation error**
```bash
cd live/dev
terraform plan -var="environment=testing"
```
![validation error](images/04-dev-terraform%20plan%20-var=environment=testing.png)

Result: Terraform immediately errors with:
`"Environment must be dev, staging, or production. Got: testing"`

No AWS API calls were made. The validation caught it before anything happened.

### Remote State

Both `dev` and `production` use an S3 backend to store state remotely:

```hcl
terraform {
  backend "s3" {
    bucket       = "belinda-terraform-state-30daychallenge"
    key          = "day11/dev/terraform.tfstate"
    region       = "us-east-1"
    use_lockfile = true
    encrypt      = true
  }
}
```

This means the state file is stored in S3 (not locally), encrypted, and locked during
operations so two people can't apply at the same time.

---

## 05 — Conditional Data Sources

**Folder:** `05-conditional-datasource/`

### The Concept

This exercise demonstrates the **greenfield vs brownfield** pattern:

- **Greenfield** — you are building from scratch, Terraform creates everything
- **Brownfield** — infrastructure already exists, Terraform looks it up and works with it

The toggle is a single boolean variable:

```hcl
variable "use_existing_vpc" {
  type    = bool
  default = false   # false = create new VPC, true = look up existing VPC
}
```

### How It Works

```hcl
# Data source — only runs when use_existing_vpc = true
data "aws_vpc" "existing" {
  count = var.use_existing_vpc ? 1 : 0
  tags  = { Name = var.existing_vpc_name }
}

# Resource — only creates when use_existing_vpc = false
resource "aws_vpc" "new" {
  count      = var.use_existing_vpc ? 0 : 1
  cidr_block = var.new_vpc_cidr
}

# Local — resolves which VPC ID to use, regardless of which path was taken
locals {
  vpc_id = var.use_existing_vpc ? data.aws_vpc.existing[0].id : aws_vpc.new[0].id
}
```

Everything downstream (security groups, subnets, etc.) just uses `local.vpc_id` and
doesn't need to know which path was taken.

### Tests Run

**Test 1 — create new VPC**
```bash
terraform plan -var="use_existing_vpc=false"
```
![plan create vpc](images/05-terraform%20plan%20-var=use_existing_vpc=false.png)

Result: Plan shows a new VPC being created (greenfield).

**Test 2 — look up existing VPC**
```bash
terraform plan -var="use_existing_vpc=true"
```
![plan lookup vpc](images/05-terraform%20plan%20-var=use_existing_vpc=true.png)

Result: No VPC creation in the plan. Terraform looks up the existing one instead (brownfield).

**Test 3 — apply and check deployment mode**
```bash
terraform apply -var="use_existing_vpc=false"
terraform output deployment_mode
```
![apply](images/05-terraform%20apply%20-var=use_existing_vpc=false.png)
![deployment mode output](images/05-terraform%20output%20deployment_mode.png)

Result:
```
deployment_mode = {
  "use_existing_vpc" = false
  "vpc_id"           = "vpc-xxxxxxxxx"
  "vpc_source"       = "new (created)"
}
```

---

## Key Patterns Learned

### 1. Centralise logic in `locals`
Never repeat a condition in multiple resources. Compute it once in `locals`, read it everywhere.

### 2. Use `count` to toggle resources
```hcl
count = var.some_flag ? 1 : 0
```
`count = 0` is Terraform's way of saying "don't create this".

### 3. Guard outputs from `count` resources
```hcl
value = var.flag ? resource.name[0].attribute : ""
```
Always guard with the same condition used on `count`, or Terraform will error on the `[0]` index.

### 4. One module, one variable, many environments
Pass `environment` into a module and let locals handle all the branching inside.
The caller stays clean and simple.

### 5. Toggle data sources the same way you toggle resources
```hcl
data "aws_vpc" "existing" { count = var.use_existing ? 1 : 0 ... }
resource "aws_vpc" "new"  { count = var.use_existing ? 0 : 1 ... }
```
Then a local resolves which one to use downstream.

---

## Project Structure

```
day_11/
├── 01-locals-conditionals/
│   ├── main.tf          # locals block + EC2 + security group + outputs
│   └── variables.tf
├── 02-conditional-resources/
│   ├── main.tf          # ASG + conditional CloudWatch alarms
│   └── variables.tf
├── 03-safe-outputs/
│   ├── main.tf          # ASG + conditional alarm + autoscaling policy
│   ├── outputs.tf       # guarded outputs using ternary
│   └── variables.tf
├── 04-environment-aware/
│   ├── live/
│   │   ├── dev/main.tf          # calls module with environment = "dev"
│   │   └── production/main.tf   # calls module with environment = "production"
│   └── modules/
│       └── webserver-cluster/
│           ├── main.tf          # full ALB + ASG + conditional resources
│           ├── variables.tf     # environment variable with validation
│           └── outputs.tf       # environment_config summary output
├── 05-conditional-datasource/
│   ├── main.tf          # greenfield vs brownfield VPC pattern
│   └── variables.tf
├── images/              # screenshots of all test runs
└── .gitignore
```

---

## Author

**Belinda Ntinyari** — 30 Days Terraform Challenge, Day 11
