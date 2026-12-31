# Terraform on AWS: 18-day curriculum

**Goal:** be comfortable using Terraform in production and ready for DevOps/Platform interviews (target: about 3 months from now).
**Format:** Day 0 plus 18 sessions of about 2 hours each. Day 7 and the EKS days (11–16) can run up to 3 hours.
**Where:** AWS `il-central-1`. Code goes to `github.com/AlonElimelech/terraform-aws-platform`, which is created on Day 1.

## How we work

| Step | Who |
|---|---|
| Write the task as a ticket with acceptance criteria | Claude |
| Make the design decision | You |
| Write the code: a complete PR, or a skeleton with `# TODO n:` gaps | Claude |
| Fill the gaps, review, run `plan`, explain the plan out loud, `apply` | You |
| Review your PR like a senior engineer | Claude |

- **AWS through Terraform:** AWS and Terraform are learned together, always from code. For each new service, the lab explains what it does, why it is set up this way and what goes wrong without it.
- **Hidden bugs:** some of Claude's PRs contain one deliberate bug or anti-pattern. Your job is to catch it in review, which trains you to review AI-written infrastructure code.
- **Fix-it exercise:** 20 minutes a day of repairing broken HCL without AI. It trains you to review code and find bugs yourself.
- **Break/fix drill:** Claude breaks the state or the infrastructure and you fix it.
- **Interview questions:** every lab ends with them. Claude then writes the lab's chapter in `docs/book/`: key ideas, lessons and the questions with answers. Days 10 and 18 are full mock interviews.

### A typical session (~2h)

| Min | Block |
|---|---|
| 5 | Recap and cost check (is anything still running from last time?) |
| 20 | Fix-it exercise (no AI) |
| 60–75 | Ticket → design call → build or review → apply |
| 15 | Break/fix drill |
| 10 | Interview questions |
| 5 | `destroy` and the leftover check (`COSTS.md`) |

## Tech choices

| Area | Choice | Why |
|---|---|---|
| Versions | Terraform 1.16, AWS provider 6.x | Current |
| State | S3 backend with native locking (`use_lockfile`), no DynamoDB | Simpler. DynamoDB locking is deprecated |
| Environments | `live/dev` and `live/prod` folders plus shared modules pinned by git tag. Terragrunt comparison on Day 10 | Most common layout, and you get to answer the "folders vs workspaces vs Terragrunt" question from experience |
| CI/CD | GitHub Actions + OIDC, tflint, checkov, infracost | No static keys. Most common in job ads |
| Testing | `terraform test` | Built in, no Go needed. Terratest covered as theory |
| Modules | VPC and IAM written by us, EKS from `terraform-aws-modules/eks` | Understand the basics, use what teams actually use |
| EKS nodes | Small on-demand managed node group for system pods, Karpenter for spot workloads | Cheap, and the most common production pattern |
| GitOps | Self-hosted Argo CD, installed once by Terraform. Argo CD then owns everything inside the cluster ("GitOps bridge") | Avoids Terraform/Helm drift. The skill carries over to any company. AWS's managed Argo CD is discussed on Day 12 |
| NAT | One NAT gateway in dev, one per AZ in prod (theory only) | Cost |

## The plan

### Phase 0: Basics check

| Day | Topic | Done |
|---|---|---|
| 0 | Hands-on basics with cheap resources (S3, security group, EC2, a local module). Fill the TODOs, then init/plan/apply/destroy and experiments. Anything shaky is marked in the book chapter. See `labs/day-00-basics/` | ✅ |

### Phase 1: AWS and HCL foundations (learn AWS by building it)

| Day | Topic | Drill | Done |
|---|---|---|---|
| 1 | Setup and safety nets: create the public repo and make the first push safely, budget alarms in Terraform, pre-commit (fmt, validate, tflint, secret scan), hide the account ID with a data source | Catch a secret before it's committed | ✅ |
| 2 | Remote state: S3 backend with native locking, versioning, encryption. Move the bootstrap state from local to S3 and solve "which comes first, the bucket or the state?" | Stuck state lock, `force-unlock` | ✅ |
| 3 | AWS networking 101 and VPC v1: subnets, route tables, internet gateway and NAT across 2 AZs. HCL: `count` vs `for_each`, `cidrsubnet`, `locals`, for-expressions | `count` index shift deletes the wrong subnets | |
| 4 | Turn the VPC into a module from scratch: inputs with validation, outputs, file layout. Move v1 into the module with `moved` blocks, without recreating anything | Refactor without destroying | |
| 5 | IAM roles and trust policies, plus load balancers: ALB, target groups, an EC2 Auto Scaling group in private subnets. `dynamic` blocks for security group rules. CloudWatch alarms that email you when targets are unhealthy | Planted security group open to 0.0.0.0/0 | |
| 6 | RDS and stateful resources: subnet and parameter groups, snapshots, Multi-AZ (theory), `lifecycle` rules, password kept in Secrets Manager rather than state, `import` blocks | Someone changed a resource in the console | |

### Phase 2: How teams work with Terraform

| Day | Topic | Drill | Done |
|---|---|---|---|
| 7 | Multi-env: `live/dev` and `live/prod` folders, module versions pinned by git tag, passing data between stacks. Connecting VPCs: build a shared-services VPC, connect it to dev with VPC peering, then replace the peering with a Transit Gateway. Multi-account AWS (theory) | Peering is active but traffic doesn't flow. Prod pointed at an unpinned module | |
| 8 | Testing: `terraform test` with mocks as the gate before a module release, plus tflint and checkov | A test catches a planted bug | |
| 9 | CI/CD: OIDC role for GitHub, plan posted as a PR comment, apply on merge with approval, infracost comment | A destructive plan in the pipeline | |
| 10 | Terragrunt: port dev and prod, `root.hcl`, `dependency` blocks, `run --all`. Then **Mock interview #1** | | |

### Phase 3: EKS platform (sessions up to 3h)

| Day | Topic | Drill | Done |
|---|---|---|---|
| 11 | EKS basics and a cluster from the community module (we read its source): control plane vs data plane, access entries, managed node group, add-ons. Start one version behind, still inside standard support (extended support costs 6× more) | Locked out of the cluster | |
| 12 | Argo CD from zero: Terraform installs it once, then Applications, sync policies, app-of-apps, ApplicationSets. Decide whether to use a separate GitOps repo | Argo CD keeps undoing a manual change | |
| 13 | Terraform-to-Argo handoff: Pod Identity roles in Terraform, LB controller and metrics-server installed by Argo CD, a sample app behind an ALB, with a Route 53 record and an ACM certificate for HTTPS | Terraform and Argo CD fight over the same resource | |
| 14 | Karpenter: the Terraform side (IAM, SQS interruption queue), NodePools through Argo CD, spot instances, consolidation | Spot node interrupted | |
| 15 | In-place upgrade, one version up: upgrade insights and deprecated-API checks, then control plane, add-ons, node group, and Karpenter replacing old nodes | Add-on version breaks after upgrade | |
| 16 | Blue/green upgrade, hands-on: a second cluster from the same code, register it in Argo CD, move the apps, shift traffic, remove the old cluster | Rollback | |

### Phase 4: Production operations and interviews

| Day | Topic | Done |
|---|---|---|
| 17 | State surgery marathon: `state mv/rm`, `removed` blocks, recovering from a half-finished apply, a major AWS provider upgrade, splitting a big state, restoring lost state from S3 versions, scheduled drift checks in CI | |
| 18 | **Mock interview #2**: concepts, a scenario, live HCL, and a design question ("Terraform for 3 environments and 20 teams"). Then the portfolio README and diagram, the final teardown check, and what to learn next (OpenTofu, HCP Terraform, policy-as-code) | |

**After Day 18:** optionally, one 1-hour session a week until interviews: a mock interview or a break/fix drill on code you already built.
