# Day 2: Remote state

**Goal:** by the end of this lab the `bootstrap/` state lives in a protected S3 bucket with locking, and you can fix a stuck lock safely.

**Time:** about 2 hours.
**Cost:** about $0. The bucket stores a few KB, and nothing here is billed by the hour. The bucket **stays up** after the lab.

**How to use this guide:** it has everything you need to finish the lab on your own. Hints and solutions are folded, so open them only after you try. Use Git Bash. A block that starts with `cd "$(git rev-parse --show-toplevel)"` first goes to the repo root, so it works from any folder in the repo. Every other block continues in the folder you are already in.

## What you build

```
before:  bootstrap/ ──> terraform.tfstate on your laptop (one copy, no lock)

after:   bootstrap/ ──> s3://tfstate-<random>/bootstrap/terraform.tfstate
                        └─ versioned, encrypted, private, HTTPS only
                        └─ terraform.tfstate.tflock exists while someone is working
```

## All the tasks

| # | Task | Where | Step |
|---|---|---|---|
| Fix 1–6 | Find and fix 6 bugs | `fix-it/main.tf` | 1 |
| Decide 1–3 | Who owns the bucket, its name, its encryption | your call | 2 |
| TODO 1 | Bucket name and destroy protection | `state-bucket.tf` | 3 |
| TODO 2 | Versioning | `state-bucket.tf` | 3 |
| TODO 3 | Encryption | `state-bucket.tf` | 3 |
| TODO 4 | Block public access | `state-bucket.tf` | 3 |
| TODO 5 | HTTPS-only policy | `state-bucket.tf` | 3 |
| TODO 6 | Expire old versions | `state-bucket.tf` | 3 |
| TODO 7 | Output the bucket name | `state-bucket.tf` | 3 |
| TODO 8 | The backend block | `bootstrap/backend.tf` (new file) | 4 |

---

## Before you start: create the branch

```bash
cd "$(git rev-parse --show-toplevel)"
git switch main && git pull
git switch -c lab/day-02
```

If the branch already exists, use `git switch lab/day-02` instead of the last line.

## Step 1: Fix-it exercise (20 min, no AI)

`fix-it/main.tf` gives each team access to its own state in a shared bucket. It has **6 bugs**. Some give an error. Others pass every check and are simply wrong. This is what the code is *supposed* to do:

1. Accept only bucket names that start with `tfstate-`.
2. Create one IAM policy for each team in the list.
3. Let each team list the bucket.
4. Let each team reach only the objects under its own folder, `<team>/`.
5. Let each team read and write its state, and create **and remove** the lock file.
6. Output a map from team name to policy ARN.

```bash
cd "$(git rev-parse --show-toplevel)"
cd labs/day-02-remote-state/fix-it
export AWS_PROFILE=terraform
terraform init
terraform validate
terraform plan -var="bucket_name=tfstate-demo"
terraform plan -var="bucket_name=my-bucket"
```

Nothing is applied, so the bucket doesn't need to exist.

**You are done when:**

- [ ] `terraform fmt -check` and `terraform validate` pass
- [ ] `tfstate-demo` plans **2 to add**, one policy for `payments` and one for `search`
- [ ] `my-bucket` is rejected by the validation message
- [ ] In the plan, the two policies are **different** from each other
- [ ] You found all 6. Three of them never cause an error

<details>
<summary>Hints</summary>

1. Check the argument order of `startswith` in the docs.
2. Which types does `for_each` accept?
3. `s3:ListBucket` is an action on the bucket. What is the ARN of a bucket, and what is the ARN of an object?
4. Where does the team name appear in the second statement?
5. How does Terraform release a lock that is a file in S3?
6. With `for_each` there isn't one policy but several. How do you loop over them in an expression?

</details>

<details>
<summary>Solutions</summary>

| # | Wrong | Fixed | Why it matters |
|---|---|---|---|
| 1 | `startswith("tfstate-", var.bucket_name)` | `startswith(var.bucket_name, "tfstate-")` | The text comes first, then the prefix. Reversed, it rejects good names |
| 2 | `for_each = var.teams` | `for_each = toset(var.teams)` | `for_each` takes a map or a set of strings, not a list |
| 3 | List on `.../*` | `"arn:aws:s3:::${var.bucket_name}"` | Listing applies to the bucket ARN. With `/*` the permission never matches |
| 4 | Objects on `.../*` | `"arn:aws:s3:::${var.bucket_name}/${each.key}/*"` | Every team could read every other team's state, including its secrets |
| 5 | Get and Put only | Add `"s3:DeleteObject"` | Without it, the lock is created and can never be removed |
| 6 | `aws_iam_policy.state_access.arn` | `{ for team, policy in aws_iam_policy.state_access : team => policy.arn }` | A resource with `for_each` is a map of instances |

**The story behind the code.** A company keeps the state of all its teams in one bucket. State can contain secrets, so `payments` must not read the state of `search`. The code creates one IAM policy per team, and each policy opens only that team's folder.

**The important parts, top to bottom:**

| Code | What it does |
|---|---|
| `variable "bucket_name"` with `validation` | Stops a wrong name at plan time, before anything reaches AWS |
| `for_each = toset(var.teams)` | Makes one copy per team. `each.key` is the team's name. A new team is one more word in the list |
| `data "aws_iam_policy_document"` | Writes the policy's JSON for you. It creates nothing in AWS |
| Statement `ListStateBucket` | Lets the team see which objects exist. It works on the **bucket** ARN |
| Statement `ReadWriteStateAndLock` | Lets the team use its state and its lock file. It works on **object** ARNs, only under its own folder |
| `resource "aws_iam_policy"` | Creates the real policy in AWS from that JSON |
| `output "policy_arns"` | Loops over the policies and returns a map: team → ARN |

**What to take from this exercise:**

- **AWS:** an IAM permission is an action **on an ARN**. The wrong ARN gives no access, or too much.
- **Terraform:** `for_each` turns one block into a map of resources, so you need a key or a loop to read them.
- **Review:** `validate` can't tell you that a policy is too open. Only reading it can.

</details>

## Step 2: Design calls (10 min)

Choose before you open the recommendation, and say your reason out loud.

**Decide 1: which state owns the state bucket?** The bucket must exist before any state can be stored in it, so which comes first?

- A: `bootstrap/`. Create the bucket with local state, then move that same state into the bucket.
- B: a separate folder whose state stays local forever.
- C: no Terraform. Create the bucket with the AWS CLI.

**Decide 2: how do you name the bucket?** Names are unique across all of AWS, and the backend block is committed to a public repo.

- A: include the account ID.
- B: a random suffix generated by the provider.
- C: any name, kept in a gitignored file and passed at `init`.

**Decide 3: which encryption?**

- A: SSE-S3, with keys that S3 manages. Free.
- B: SSE-KMS, with your own KMS key. $1 a month per key.

<details>
<summary>Recommendations</summary>

1. **A.** Everything is in code and nothing is left on your laptop. The cost: the bucket's own state is inside the bucket, so before you ever delete it you must move that state back out. B leaves one state with no backup or lock. C is common too, but nobody can see the settings in code.
2. **B.** A would publish the account ID. The name is not a secret, because access is controlled by IAM. C also works, and you use that technique in Step 6.
3. **A** for this lab. In production many teams choose B: reading the state then also needs permission on the key, and each use of the key is logged in CloudTrail.

</details>

## Step 3: Build the state bucket (30 min)

> **Ticket:** as a platform engineer, I want a protected bucket for Terraform state, so we can't lose it, leak it or delete it by mistake.

```bash
cd "$(git rev-parse --show-toplevel)"
mv labs/day-02-remote-state/state-bucket.tf bootstrap/state-bucket.tf
```

**Why the bucket needs all of this.** The state is a map of your infrastructure and can contain passwords in plain text. Each setting protects against a different accident:

| Setting | What goes wrong without it |
|---|---|
| Destroy protection | One `terraform destroy` tries to remove the bucket that holds the state |
| Versioning | A damaged or deleted state has no older copy to restore |
| Encryption | You can't show which keys protect the data. S3 already encrypts new objects by default, so this makes the choice explicit |
| Public access block | One wrong policy or ACL can open the state to the internet |
| HTTPS-only policy | A client could send or read the state over plain HTTP |
| Expiring old versions | Every apply that changes the state adds a version, and old ones (with old secrets) stay forever |

In AWS these are separate settings on one bucket, which is why Terraform has a separate resource for each.

Fill TODOs 1–7. The docs are at [`aws_s3_bucket`](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket) and the pages next to it.

- **TODO 1:** a name that starts with `tfstate-` plus a random suffix, and a `lifecycle` block that makes Terraform refuse to destroy the bucket.
- **TODO 2:** versioning `Enabled`.
- **TODO 3:** SSE-S3 encryption.
- **TODO 4:** all four public access settings on.
- **TODO 5:** one `Deny` statement for all principals and all S3 actions, on the bucket **and** its objects, when the request is not HTTPS.
- **TODO 6:** delete noncurrent versions after 90 days.
- **TODO 7:** output the bucket's name.

<details>
<summary>Hints</summary>

- TODO 1: `bucket_prefix`, not `bucket`. The protection is `prevent_destroy`.
- TODOs 2 and 4: you have both in the Day 0 bucket module.
- TODO 3: `rule` → `apply_server_side_encryption_by_default`. SSE-S3 is called `AES256`.
- TODO 5: the condition key is `aws:SecureTransport`. A bucket and its objects have different ARNs.
- TODO 6: `noncurrent_version_expiration`, **not** `expiration`, which would remove the live state. An empty `filter {}` means "every object".

</details>

<details>
<summary>Solution</summary>

```hcl
resource "aws_s3_bucket" "state" {
  bucket_prefix = "tfstate-"

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket                  = aws_s3_bucket.state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

data "aws_iam_policy_document" "state_tls_only" {
  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [aws_s3_bucket.state.arn, "${aws_s3_bucket.state.arn}/*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "state" {
  bucket = aws_s3_bucket.state.id
  policy = data.aws_iam_policy_document.state_tls_only.json

  # S3 can reject two bucket settings that change at the same moment.
  depends_on = [aws_s3_bucket_public_access_block.state]
}

resource "aws_s3_bucket_lifecycle_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    id     = "expire-old-state-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }

  depends_on = [aws_s3_bucket_versioning.state]
}

output "state_bucket_name" {
  description = "Name of the state bucket. Every backend block uses it."
  value       = aws_s3_bucket.state.bucket
}
```

</details>

`bootstrap/` runs with the `default` profile:

```bash
cd "$(git rev-parse --show-toplevel)"
cd bootstrap
export AWS_PROFILE=default
terraform fmt && terraform validate
terraform plan -out=day02.tfplan     # expect: 6 to add, 0 to change, 0 to destroy
```

Explain the plan out loud. **Stop if it changes or destroys anything that already exists.** Then:

```bash
terraform apply day02.tfplan
terraform output -raw state_bucket_name
```

Copy the bucket name. You need it in the next step.

## Step 4: Move the state to S3 (20 min)

> **Ticket:** as a platform engineer, I want the `bootstrap/` state in the bucket, without recreating anything.

**1. Back up the state first,** outside the repo:

```bash
cd "$(git rev-parse --show-toplevel)"
cd bootstrap
export AWS_PROFILE=default
terraform state pull > ~/bootstrap-day02.tfstate
terraform state list | wc -l          # remember this number
```

**2. TODO 8:** create `bootstrap/backend.tf` with an `s3` backend:

- the bucket name you copied
- the key `bootstrap/terraform.tfstate`
- the region `il-central-1`
- encryption on
- native S3 locking on, with no DynamoDB table

Also change `required_version` in `bootstrap/main.tf` to `">= 1.11"`, the first version where native S3 locking is no longer experimental.

<details>
<summary>Hints</summary>

- The `backend` block goes inside a `terraform` block.
- You can't use variables, references or data sources in it. Terraform reads the backend before it evaluates anything else, so the bucket name must be plain text.
- The locking argument is `use_lockfile`.

</details>

<details>
<summary>Solution</summary>

```hcl
terraform {
  backend "s3" {
    bucket       = "tfstate-REPLACE-WITH-YOUR-SUFFIX"
    key          = "bootstrap/terraform.tfstate"
    region       = "il-central-1"
    encrypt      = true
    use_lockfile = true
  }
}
```

</details>

**3. See what happens without a migration:**

```bash
terraform plan                        # expect: Error: Backend initialization required
```

**4. Migrate:**

```bash
terraform init -migrate-state         # read the question, then answer: yes
```

**5. Prove that nothing was lost:**

```bash
terraform state list | wc -l          # the same number as before
terraform plan                        # expect: No changes
BUCKET=$(terraform output -raw state_bucket_name)
aws s3 ls "s3://$BUCKET/bootstrap/"   # expect: terraform.tfstate
```

**Don't continue until the plan says `No changes`.** If it wants to create everything again, Terraform is looking at an empty state. Don't apply. Open "If the migration goes wrong".

<details>
<summary>If the migration goes wrong</summary>

| Problem | Do this |
|---|---|
| `AccessDenied` or `NoSuchBucket` | Check `echo $AWS_PROFILE` (must be `default`), then the bucket name and region in `backend.tf` |
| You answered `no` and the new state is empty | Run `terraform state push ~/bootstrap-day02.tfstate`, then `terraform plan` |
| You want to go back to local state | Delete `backend.tf`, then run `terraform init -migrate-state` again |

</details>

## Step 5: Look at what you built (10 min)

Make one more version of the state and see the history:

```bash
cd "$(git rev-parse --show-toplevel)"
cd bootstrap
export AWS_PROFILE=default
BUCKET=$(terraform output -raw state_bucket_name)
aws s3api get-bucket-versioning --bucket "$BUCKET"            # expect: Enabled
aws s3api get-public-access-block --bucket "$BUCKET"          # expect: four times true
aws s3api list-object-versions --bucket "$BUCKET" --prefix bootstrap/ \
  --query "Versions[].[Key,LastModified,IsLatest]" --output table
```

Now test the destroy protection. This is a plan, so nothing is deleted:

```bash
terraform plan -destroy               # expect: Error: Instance cannot be destroyed
```

When everything works, delete the copies on your laptop. They are plain text and contain your email address:

```bash
ls terraform.tfstate* *.tfplan        # look before you delete
rm -f terraform.tfstate terraform.tfstate.backup *.tfplan
terraform plan                        # expect: still No changes
```

Keep `~/bootstrap-day02.tfstate` until the end of the lab.

## Step 6: Break/fix drill: a stuck lock (15 min)

> **Ticket:** a colleague's laptop crashed during an apply. Now every plan fails with a lock error.

The `drill/` folder has its own small state in the same bucket and creates nothing in AWS. Its backend block has no bucket name, so you pass it at `init`. This is called **partial configuration**.

**Terminal 1:**

```bash
cd "$(git rev-parse --show-toplevel)"
export AWS_PROFILE=terraform
export BUCKET=$(terraform -chdir=bootstrap output -raw state_bucket_name)
echo "$BUCKET"                                       # must print tfstate-... If it is empty, stop here
cd labs/day-02-remote-state/drill
terraform init -backend-config="bucket=$BUCKET"
terraform apply                                      # answer yes: 1 added
terraform apply -replace=terraform_data.demo         # DON'T answer. Leave it waiting
```

**Terminal 2:** open it while terminal 1 is waiting.

```bash
cd "$(git rev-parse --show-toplevel)"
export AWS_PROFILE=terraform
export BUCKET=$(terraform -chdir=bootstrap output -raw state_bucket_name)
echo "$BUCKET"                                       # must print tfstate-... If it is empty, stop here
cd labs/day-02-remote-state/drill
terraform plan                                       # expect: Error acquiring the state lock
aws s3 cp "s3://$BUCKET/labs/day-02-drill/terraform.tfstate.tflock" -    # the lock is a small JSON file
```

Here the lock does its job: someone really is working. Read `Who`, `Operation` and `Created` in the error.

**Now crash the colleague.** In terminal 2, with no other Terraform running on your computer:

```bash
taskkill //F //IM terraform.exe
terraform plan                                       # expect: still locked, and nobody is working
```

**Your turn:** release the lock safely, and prove that it worked. What do you check before you unlock?

<details>
<summary>Hint</summary>

`terraform force-unlock -help`. The ID is in the error message.

</details>

<details>
<summary>Solution</summary>

1. **Check that nobody is working.** Read `Who` and `Created`, ask that person, and check for a running CI job.
2. Unlock with the ID from the error:

   ```bash
   terraform force-unlock <LOCK_ID>                  # answer: yes
   ```

3. Run `terraform plan` and read it. A crash in the middle of an apply can leave changes in AWS that never reached the state. Here it says `No changes`, because the apply never started.

**Never do this:** unlock while an apply is still running. Two writers can overwrite each other's state. Running with `-lock=false` has the same risk.

</details>

**Clean up the drill:**

```bash
terraform destroy                                    # answer yes: 1 destroyed
aws s3 rm "s3://$BUCKET/labs/day-02-drill/" --recursive
```

## Step 7: Commit and open a pull request (10 min)

```bash
cd "$(git rev-parse --show-toplevel)"
git add .
git status --short                    # no .tfvars, .tfstate or .tfplan files
git commit -m "feat(bootstrap): move state to s3 with native locking"
git push -u origin lab/day-02
gh pr create --base main --title "Day 2: remote state in S3" \
  --body "Adds a protected state bucket and moves the bootstrap state into it."
gh pr view --web
```

Expect 4 hooks to pass. If `tflint` or `validate` fails in `fix-it/`, finish Step 1 first. Review the PR on GitHub before you merge.

## Step 8: Leftover check (5 min)

**Don't destroy the state bucket.** It holds the `bootstrap/` state, and the next labs use it too. Run the leftover check from [`COSTS.md`](../../COSTS.md). Every command must print `[]`.

Then delete the backup:

```bash
rm ~/bootstrap-day02.tfstate
```

## Interview questions: answer them out loud to Claude

1. Why do teams use remote state? What does the S3 backend give you?
2. The state bucket is created by Terraform, but Terraform needs it for the state. How do you solve that?
3. How does native S3 locking work, and what did it replace?
4. Every plan fails with "Error acquiring the state lock". What do you do?
5. The state file was overwritten with a bad version. How does your setup help you recover?
6. Who should be able to read the state, and how do you protect it?
7. Why can't you use a variable in the backend block, and what do you do when each environment needs a different backend?
8. What is the difference between `terraform init -migrate-state` and `terraform init -reconfigure`?

The answers go into the Day 2 chapter in `docs/book/` after the interview.

## Done when

- [ ] All 6 bugs in `fix-it/` are fixed
- [ ] TODOs 1–8 are done
- [ ] The `bootstrap/` state is in S3 and the plan says `No changes`
- [ ] No state files are left on your laptop
- [ ] You created a stuck lock and released it safely
- [ ] Day 2 is merged through a PR
- [ ] The leftover check prints only `[]`
- [ ] Questions answered to Claude, and the Day 2 chapter read
