# Day 0: The basics, hands-on

**Goal:** by the end of this lab you can explain init, plan, apply and destroy, providers, resources vs data sources, variables, outputs, state and modules, all from something you ran yourself.

**Time:** about 1–1.5 hours.
**Cost:** about $0.05. A `t3.micro` costs $0.012/h and its public IP $0.005/h. The S3 bucket costs about $0.

## What you build

```
default VPC (already exists, read with a data source)
 └─ security group: HTTP (port 80) from your IP only
     └─ EC2 t3.micro running nginx, AMI looked up with a data source
S3 bucket (versioned, private), created by a local module
```

## Files (this layout is the standard convention)

| File | What goes there |
|---|---|
| `providers.tf` | The `terraform {}` block (Terraform and provider versions) and the provider settings |
| `variables.tf` | Inputs |
| `main.tf` | Data sources, resources and module calls |
| `outputs.tf` | Values printed after `apply`, which other stacks and scripts can also read |
| `modules/bucket/` | A child module. It has the same three-file layout |
| `terraform.tfvars.example` | Example input values. Your real `terraform.tfvars` is gitignored |

## Step 1: Setup (5 min)

```powershell
git checkout -b lab/day-00
cd labs/day-00-basics
$env:AWS_PROFILE = "terraform"         # this terminal now acts as the IAM user "terraform"
aws sts get-caller-identity            # Arn should end in user/terraform
(Invoke-RestMethod https://checkip.amazonaws.com).Trim()   # your public IP
Copy-Item terraform.tfvars.example terraform.tfvars        # then put your IP in it, with /32 at the end
```

## Step 2: Fill the TODOs (30–40 min)

There are 8 numbered gaps. To list them, run `git grep -n "TODO"` or search in VS Code.

- **Fill TODO 1 before running `init`.** Without a version pin, `init` grabs the newest provider, which might be a major version your code was never written for.
- **Then run `terraform init`.** Fill TODOs 2–8, running `terraform fmt` and `terraform validate` as you go.
- **Use the [AWS provider docs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs).** Every resource page has examples. If you're stuck for more than 10 minutes, ask Claude for a hint rather than the answer.

## Step 3: `init`, `plan`, `apply`

```powershell
terraform init                   # then look inside .terraform/ and open .terraform.lock.hcl
terraform plan -out=day00.tfplan # read the whole plan: how many to add, and what is "(known after apply)"?
terraform apply day00.tfplan     # no yes/no prompt. Why?
terraform output                 # open web_url in a browser. nginx needs about a minute after boot
```

## Step 4: Experiments (30 min)

For each change, first **predict** what `terraform plan` will show (`+`, `~`, `-/+` or `-`), then run it and check. Revert each change after you check it.

| # | Change | What to notice |
|---|---|---|
| 1 | Add the tag `Owner = "me"` to `aws_instance.web` | `~` update in place |
| 2 | Set `instance_type = "t3.small"` in `terraform.tfvars` | Still `~` in place, but AWS has to **stop and start** the instance, which means downtime |
| 3 | Set `instance_type = "t3.large"` | Your validation from TODO 2 stops it before AWS is ever called |
| 4 | Edit the `<h1>` text in `user_data`, then apply | Plan says update and apply succeeds, but the page **doesn't change**. Why? Next, add `user_data_replace_on_change = true` and plan again. Now it's `-/+`: a new instance with a new IP |
| 5 | In the AWS console, add the tag `Drift = "yes"` to the instance by hand, then run `terraform plan` | That's drift: Terraform wants to remove the tag, because the code is the source of truth |
| 6 | `terraform state list`, `terraform state show aws_instance.web`, then open `terraform.tfstate` in an editor | What does state hold, and why is it gitignored? |
| 7 | Run `terraform console` and try `data.aws_vpc.default.cidr_block`, `cidrsubnet("10.0.0.0/16", 8, 2)`, `upper(var.name)` and `module.artifacts` | The console is a playground for expressions |
| 8 | `terraform output -json` | This is how CI scripts read outputs |

## Step 5: Destroy and check (5 min)

```powershell
terraform destroy
```

Then run the **leftover check** from [`COSTS.md`](../../COSTS.md). Every command must print `[]`.

## Step 6: Review

Commit your work on `lab/day-00`, then tell Claude **"review day 0"**. GitHub PRs start on Day 1, so for this lab Claude reviews your local diff.

## Interview questions: answer them out loud to Claude

1. What exactly does `terraform init` download and create? Should `.terraform.lock.hcl` be committed? What about `.terraform/`?
2. What does `plan` compare against what?
3. `terraform apply` vs `terraform apply day00.tfplan`: which one does CI use, and why?
4. What does `~> 6.0` allow? How is `~> 6.0.0` different?
5. Resource vs data source vs module: explain each in one sentence.
6. Where can a variable's value come from, and which source wins?
7. Why did changing `instance_type` update in place, while `user_data` with the replace flag recreated the instance? Who decides that, Terraform or the provider?
8. What is in `terraform.tfstate`, why is it gitignored, and what goes wrong when two people each keep state on their laptops?
9. Why do production teams almost never run `terraform destroy`? What protects them from it by accident?
10. You added a tag in the console and Terraform removed it. Is that good or bad?

## Done when

- [ ] All 8 TODOs are filled, and `fmt` and `validate` pass
- [ ] Applied, and you saw the nginx page
- [ ] All 8 experiments done
- [ ] Destroyed, and the leftover check prints only `[]`
- [ ] Questions answered to Claude, with any gaps written down in `NOTES.md`
