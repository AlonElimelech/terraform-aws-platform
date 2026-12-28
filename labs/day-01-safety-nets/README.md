# Day 1: Setup and safety nets

**Goal:** by the end of this lab the repo is public, a secret scan runs before every commit, and AWS emails you before a forgotten resource gets expensive.

**Time:** about 2 hours.
**Cost:** about $0. An AWS Budget that only sends alerts is free, and the fix-it exercise is never applied.

**How to use this guide:** it has everything you need to finish the lab on your own. Hints and solutions are folded, so open them only after you try. Every command block starts from the **repo root**, in Git Bash.

## What you build

```
git commit ──> pre-commit: fmt, validate, tflint, secret scan ──> commit accepted or blocked
git push   ──> github.com/AlonElimelech/terraform-aws-platform (public)
AWS Budget ──> email when the forecast passes $20, and again when actual spend passes $40
```

## All the tasks

| # | Task | Where | Step |
|---|---|---|---|
| Fix 1–6 | Find and fix 6 bugs | `fix-it/main.tf` | 1 |
| Decide 1–3 | Commit email, budget location, alert address | your call | 3 |
| TODO 1 | Validate the alert email | `budget.tf` | 4 |
| TODO 2 | Budget type, period and limit | `budget.tf` | 4 |
| TODO 3 | Alert on forecasted spend over $20 | `budget.tf` | 4 |
| TODO 4 | Alert on actual spend over $40 | `budget.tf` | 4 |
| TODO 5 | `tflint` hook | `.pre-commit-config.yaml` (repo root) | 5 |
| TODO 6 | `gitleaks` hook | `.pre-commit-config.yaml` (repo root) | 5 |
| TODO 7 | Pin versions in the Day 0 bucket module | `labs/day-00-basics/modules/bucket/versions.tf` (new file) | 5 |

---

## Step 1: Fix-it exercise (20 min, no AI)

`fix-it/main.tf` has **6 bugs**. Some give an error. Others pass every check and are simply wrong, so you have to read the code and the plan. This is what the code is *supposed* to do:

1. Pin the AWS provider so a new **major** version can never be installed by surprise.
2. Accept only `dev` or `prod` as the environment.
3. Name the bucket `fixit-<environment>-<account id>`, reading the account ID from AWS.
4. Turn on versioning **for that bucket**.
5. Set versioning to `Enabled` in prod and `Suspended` in dev.
6. Output the bucket's ARN.

```bash
cd labs/day-01-safety-nets/fix-it
export AWS_PROFILE=terraform
terraform init
terraform validate
terraform plan -var="environment=dev"
terraform plan -var="environment=prod"
terraform plan -var="environment=test"
```

**You are done when:**

- [ ] `terraform fmt -check` and `terraform validate` pass
- [ ] `dev` plans **2 to add**, with versioning `Suspended`
- [ ] `prod` plans **2 to add**, with versioning `Enabled`
- [ ] `test` is rejected by the validation message
- [ ] In the plan, the versioning resource's `bucket` is `(known after apply)`
- [ ] You found all 6. Two of them never cause an error or a warning in `plan`

The plan output contains your account ID, so don't paste it anywhere public.

<details>
<summary>Hints</summary>

1. What does `>=` allow when version 7.0 comes out?
2. Can one value equal `dev` **and** `prod` at the same time?
3. How does the address of a data source start?
4. What is the difference between `"text"` and a reference?
5. Read the conditional out loud: "if prod, then ...".
6. Check the "Attribute Reference" section of `aws_s3_bucket` in the docs.

</details>

<details>
<summary>Solutions</summary>

| # | Wrong | Fixed | Why it matters |
|---|---|---|---|
| 1 | `version = ">= 6.0"` | `version = "~> 6.0"` | `>=` also allows 7.0, which can break your code |
| 2 | `== "dev" && ... == "prod"` | `contains(["dev", "prod"], var.environment)` | `&&` can never be true here, so every value was rejected |
| 3 | `aws_caller_identity.current...` | `data.aws_caller_identity.current.account_id` | Without `data.`, Terraform looks for a resource |
| 4 | `bucket = "aws_s3_bucket.this.id"` | `bucket = aws_s3_bucket.this.id` | In quotes it is plain text: a wrong bucket name, and no dependency between the two resources |
| 5 | `? "Suspended" : "Enabled"` | `? "Enabled" : "Suspended"` | Valid code, but prod loses its protection |
| 6 | `.bucket_arn` | `.arn` | The attribute doesn't exist |

</details>

## Step 2: Install the tools (5 min)

```bash
pip install pre-commit
winget install --id TerraformLinters.tflint -e
winget install --id Gitleaks.Gitleaks -e
```

Close VS Code completely and open it again so it picks up the new `PATH`, then check:

```bash
pre-commit --version && tflint --version && gitleaks version
```

## Step 3: Design calls (10 min)

Choose before you open the recommendation, and say your reason out loud. Interviewers ask for the reason.

**Decide 1: which email goes in the commits?** Every commit contains your personal address, and it becomes public with the first push.

- A: keep it.
- B: switch to a GitHub `noreply` address and rewrite the existing commits. This changes every commit hash.

**Decide 2: which folder and state should own the budget?** Every lab ends with `terraform destroy`, but the alarms must survive all 18 days.

- A: this lab folder.
- B: `bootstrap/`, which already holds the account-level IAM setup and is never destroyed.
- C: a new folder with its own state.

**Decide 3: how does Terraform get the alert address without committing it?**

- A: a `default` in the variable.
- B: `terraform.tfvars`, which is gitignored.
- C: a secrets manager.

<details>
<summary>Recommendations</summary>

1. **B.** Rewriting is safe now because nobody else has a copy. After the push it would mean a force-push, and the old commits could already be copied.
2. **B.** It is an account-level resource with the same lifetime as the rest of `bootstrap/`. C also works, but it adds a state to manage for one resource.
3. **B.** A would publish it. C is for real secrets: an email address is private, not a credential. It will still appear in the state file, which is one more reason state is never committed.

</details>

**If you chose B in Decide 1**, run this from the repo root:

```bash
git bundle create ../terraform-lab-backup.bundle --all    # full backup first
export NOREPLY=$(gh api user --jq '"\(.id)+\(.login)@users.noreply.github.com"')
echo "$NOREPLY"                                           # must not be empty
git config user.email "$NOREPLY"
FILTER_BRANCH_SQUELCH_WARNING=1 git filter-branch --env-filter \
  'export GIT_AUTHOR_EMAIL="$NOREPLY" GIT_COMMITTER_EMAIL="$NOREPLY"' -- --branches
git log --branches --format='%ae %ce' | sort -u           # expect only the noreply address
```

`git filter-branch` refuses to run if tracked files have uncommitted changes. In that case run `git stash` before it and `git stash pop` after it.

## Step 4: Budget alarms (25 min)

> **Ticket:** as the account owner, I want an email before my AWS spending gets out of hand.

Move the skeleton to the folder you chose. For `bootstrap/`:

```bash
mv labs/day-01-safety-nets/budget.tf bootstrap/budget.tf
echo 'alert_email = "you@example.com"' > bootstrap/terraform.tfvars   # put your real address here
git check-ignore bootstrap/terraform.tfvars                           # must print the path
```

Fill these in `budget.tf`, using the [`aws_budgets_budget` docs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/budgets_budget):

- **TODO 1:** a `validation` block that rejects a value without an `@`.
- **TODO 2:** a monthly `COST` budget with a limit of 40 USD. This takes 4 arguments.
- **TODO 3:** a `notification` block that emails you when **forecasted** spend passes 20 dollars.
- **TODO 4:** a `notification` block that emails you when **actual** spend passes 40 dollars.

<details>
<summary>Hints</summary>

- TODO 1: look at `can()`, `regex()` or `strcontains()`.
- TODO 2: the arguments are `budget_type`, `time_unit`, `limit_amount` and `limit_unit`.
- TODOs 3 and 4: each block takes 5 arguments. `threshold_type` can be a percentage or an absolute value. Which one matches "20 dollars"?

</details>

<details>
<summary>Solution</summary>

```hcl
variable "alert_email" {
  description = "Address that receives the budget alerts. Set it in terraform.tfvars, which is gitignored."
  type        = string

  validation {
    condition     = strcontains(var.alert_email, "@")
    error_message = "alert_email must be an email address."
  }
}

resource "aws_budgets_budget" "monthly" {
  name         = "monthly-total"
  budget_type  = "COST"
  time_unit    = "MONTHLY"
  limit_amount = "40"
  limit_unit   = "USD"

  notification {
    notification_type          = "FORECASTED"
    comparison_operator        = "GREATER_THAN"
    threshold                  = 20
    threshold_type             = "ABSOLUTE_VALUE"
    subscriber_email_addresses = [var.alert_email]
  }

  notification {
    notification_type          = "ACTUAL"
    comparison_operator        = "GREATER_THAN"
    threshold                  = 40
    threshold_type             = "ABSOLUTE_VALUE"
    subscriber_email_addresses = [var.alert_email]
  }
}
```

</details>

`bootstrap/` runs with the `default` profile, not `terraform`:

```bash
cd bootstrap
export AWS_PROFILE=default
terraform init
terraform fmt && terraform validate
terraform plan -out=day01.tfplan     # expect: 1 to add, 0 to destroy
```

**Stop if the plan destroys anything, or changes something you can't explain.** The IAM user you work with lives in this state.

One change is expected if you gave the access key a description in the AWS console: `aws_iam_user.terraform` loses a tag named after the key ID. The console stores that description as a tag on the user, and the tag isn't in the code, so Terraform sees drift. Removing it deletes only the description, and the key keeps working.

Explain the plan out loud, then:

```bash
terraform apply day01.tfplan
aws budgets describe-budgets --account-id "$(aws sts get-caller-identity --query Account --output text)" \
  --query "Budgets[].[BudgetName,BudgetLimit.Amount]" --output text
export AWS_PROFILE=terraform         # back to the normal profile
```

**Good to know:** a budget only sends alerts and never stops the spending. Its data can be several hours old, and AWS needs about 5 weeks of usage history before it can forecast, so the $20 alert may stay quiet at first.

## Step 5: Pre-commit hooks (15 min)

> **Ticket:** as a maintainer of a public repo, I want bad commits blocked on my laptop.

`.pre-commit-config.yaml` in the repo root already has the `fmt` and `validate` hooks. Copy their structure and add:

- **TODO 5:** a `tflint` hook that lints every folder in the repo.
- **TODO 6:** a `gitleaks` hook that scans the staged changes. It must run for every file type, not only `.tf`.

<details>
<summary>Hints</summary>

- TODO 5: see `tflint --help` for the option that covers every folder.
- TODO 6: see `gitleaks git --help`. You need the options for pre-commit, for staged changes, and for hiding the secret in the output. In the hook itself, `always_run: true` replaces `files`.

</details>

<details>
<summary>Solution</summary>

```yaml
      - id: tflint
        name: tflint
        entry: tflint --recursive
        language: system
        files: \.tf$
        pass_filenames: false

      - id: gitleaks
        name: gitleaks
        entry: gitleaks git --pre-commit --staged --redact
        language: system
        always_run: true
        pass_filenames: false
```

</details>

```bash
pre-commit install            # once per clone: adds the git hook
pre-commit run --all-files    # first run, expect: only tflint fails
```

**TODO 7:** `tflint` finds 2 real problems in your Day 0 code: the module `labs/day-00-basics/modules/bucket` never says which Terraform and AWS provider versions it needs. Create a `versions.tf` in that folder that fixes both, then run `pre-commit run --all-files` again. Expect 4 hooks, all `Passed`.

<details>
<summary>Solution</summary>

```hcl
terraform {
  required_version = ">= 1.6"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}
```

There is no `provider` block here: a module says which versions it needs, and the caller configures the provider.

</details>

| If this fails | Do this |
|---|---|
| `terraform fmt` | Run `terraform fmt -recursive` |
| `terraform validate` or `tflint` in `fix-it/` | Finish Step 1 first |
| `tflint` in `labs/day-01-safety-nets/` | `budget.tf` is still there. Finish Step 4 first |
| `tflint` in `modules/bucket/` | That's TODO 7 |
| `Executable not found` | Restart VS Code so it picks up the new `PATH` |

## Step 6: Break/fix drill: block a secret (15 min)

This runs before the first push on purpose. The command generates a random key that looks real and opens nothing:

```bash
echo "aws_access_key_id = \"AKIA$(LC_ALL=C tr -dc 'A-Z2-7' </dev/urandom | head -c 16)\"" > leak.txt
git add leak.txt
git commit -m "test: leak a key"      # expect: gitleaks Failed, and no commit
git log --oneline -1                  # the last commit is still the old one
git restore --staged leak.txt && rm leak.txt
```

If the commit went through, undo it with `git reset --soft HEAD~1`, then check that you ran `pre-commit install`.

Now answer: the same key was pushed to a public repo an hour ago. What do you do first?

<details>
<summary>Answer</summary>

1. **Deactivate the key in AWS.** Bots find keys on GitHub within minutes, so this comes before any Git work.
2. Create a new key if one is needed, and update whatever used the old one.
3. Check CloudTrail for what the key did, and look for new users, keys and resources in **all** regions.
4. Then clean the Git history. This is the least urgent step, because the key is already dead and may have been copied.
5. Prevent the next one: secret scanning in CI, GitHub push protection, and short-lived credentials instead of keys.

</details>

## Step 7: First public push (15 min)

**1. Commit your work.** Look at the list of staged files before you commit:

```bash
git add .
git status --short                    # no .tfvars, .tfstate or .tfplan files
git commit -m "feat(labs): add day 1 budget alarms and pre-commit hooks"
```

**2. Scan the full history,** not only the latest files:

```bash
gitleaks git --log-opts="--branches" --redact     # expect: no leaks found
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
echo "${#ACCOUNT_ID}"                             # expect: 12
git log --branches -p | grep -c "$ACCOUNT_ID"     # expect: 0
```

**Don't continue until both scans are clean.** After the push it's public for good.

**3. Create `main` and the repo, then push.** `main` starts from the finished Day 0:

```bash
git branch main lab/day-00
gh repo create AlonElimelech/terraform-aws-platform --public --source=. --remote=origin \
  --description "Terraform on AWS: an 18-day hands-on program"
git push -u origin main               # first branch pushed, so it becomes the default
git push -u origin lab/day-01
```

**4. Open the pull request and review it on GitHub** as if someone else wrote it, then merge:

```bash
gh pr create --base main --title "Day 1: budget alarms and pre-commit hooks" \
  --body "Adds monthly budget alerts and local commit checks (fmt, validate, tflint, gitleaks)."
gh pr view --web
gh pr merge --merge --delete-branch   # after your review
git switch main && git pull
```

## Step 8: Leftover check (5 min)

Nothing in this lab needs `destroy`: the fix-it was never applied, and the budget stays on purpose. Still run the leftover check from [`COSTS.md`](../../COSTS.md). Every command must print `[]`.

## Interview questions: answer them out loud to Claude

1. A real AWS key was pushed to a public repo. What do you do, and in what order?
2. Why isn't deleting the secret in a new commit enough?
3. Pre-commit hooks can be skipped with `--no-verify`. So what are they good for, and what enforces the rules?
4. What do `terraform validate` and `tflint` each catch that the other doesn't?
5. How do you use the account ID in Terraform without hardcoding it?
6. Does marking a variable `sensitive = true` keep its value out of the state?
7. Forecasted vs actual budget alerts: why have both? Does an AWS Budget stop the spending?

The answers go into the Day 1 chapter in `docs/book/` after the interview.

## Done when

- [ ] All 6 bugs in `fix-it/` are fixed
- [ ] TODOs 1–7 are done
- [ ] The budget is applied and visible in the AWS console
- [ ] Pre-commit blocked the fake key
- [ ] The history scans are clean, the repo is public, and Day 1 is merged through a PR
- [ ] The leftover check prints only `[]`
- [ ] Questions answered to Claude, and the Day 1 chapter read
