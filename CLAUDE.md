# terraform-lab

An 18-day program for learning Terraform with AWS in region `il-central-1`, aimed at production skills and job interviews.

- The plan and progress tracker are in `CURRICULUM.md`. Prices and the teardown check are in `COSTS.md`.
- From Day 1 the repo is public at `github.com/AlonElimelech/terraform-aws-platform`.

## Layout

- `bootstrap/`: the IAM user `terraform` and the group `terraform-admins`. Run it with the `default` AWS profile. Its state is local and moves to S3 on Day 2.
- `labs/day-NN-<topic>/`: one folder per lab, each with its own `README.md`. Everything outside `bootstrap/` uses the `terraform` AWS profile, selected through `AWS_PROFILE` and never written in code.

## How we work

1. Each task is a ticket. The user makes the design call. Claude writes the code, either complete as a PR or as a skeleton with numbered `# TODO n:` gaps for the user to fill. The user reviews, runs it and explains the plan. Claude reviews the result.
2. Some of Claude's PRs hide one deliberate bug or anti-pattern for the user to catch. Never hint at it before the user's review, and reveal it afterwards.
3. Every session includes a 20-minute fix-it exercise without AI (broken HCL that the user repairs) and a break/fix drill. It ends with interview questions, `destroy`, and the leftover check from `COSTS.md`.
4. Every lab has a `README.md`, written before the lab starts. It must be a complete guide the user can follow without Claude: every TODO, command and expected result, with hints and solutions folded in `<details>`.
5. All materials are written in English.

## Rules

- **No test framework.** This repo opts out of the global testing rules. The checks are `terraform fmt -check`, `terraform validate` and reviewing `terraform plan`. `terraform test` appears on Day 8 as a lesson topic, not as a repo requirement.
- **The user runs all `terraform` commands** (init/plan/apply/destroy).
- Never put secrets (access keys, passwords) in `.tf` files or Terraform state.
- **The repo is public.** Never write the AWS account ID in committed files. Read it with `data "aws_caller_identity"` instead.
- **Prices before applying.** Before a lab adds a new billable resource, state its `il-central-1` price (see `COSTS.md`).
