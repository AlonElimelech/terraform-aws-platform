# Costs: `il-central-1` (Tel Aviv)

Prices were pulled from the AWS Pricing API on 2026-11-17 (VPC peering, Transit Gateway, CloudWatch and Route 53 on 2026-12-30) and are on-demand USD unless marked otherwise. Spot prices change all the time, so treat the spot figures below as a snapshot.

## Price list

| Resource | Price | Used on |
|---|---|---|
| EKS control plane, standard support | $0.10 / h per cluster | Days 11–16 |
| EKS **extended support** (version too old) | **+$0.50 / h**, so $0.60 / h in total | Avoid it. Lesson on Day 15 |
| EC2 `t3.micro` | $0.012 / h | Days 0, 5 |
| EC2 `t4g.medium`, on-demand (EKS system nodes) | $0.0386 / h | Days 11–16 |
| EC2 `t4g.medium`, spot (Karpenter) | ~$0.015 / h | Days 14–16 |
| EC2 `t3.medium`, on-demand / spot | $0.0479 / ~$0.016 per h | Fallback |
| NAT gateway | $0.0504 / h **+ $0.0504 / GB** of traffic | Days 3–5, 11–16 |
| Public IPv4 address (in use or idle) | $0.005 / h each | Everywhere |
| Application Load Balancer | $0.0265 / h + $0.0084 / LCU-h | Days 5, 13–16 |
| VPC peering | Free to create, $0.01 / GB in each direction between AZs | Day 7 |
| Transit Gateway | **$0.055 / h for each attached VPC** + $0.02 / GB | Day 7 |
| CloudWatch alarm | $0.10 / month each | Day 5 |
| Route 53 hosted zone | $0.50 / month, plus the yearly price of a domain | Day 13 |
| RDS `db.t4g.micro` PostgreSQL, Single-AZ | $0.018 / h | Day 6 |
| RDS gp3 storage | $0.153 / GB-month (20 GB ≈ $0.004 / h) | Day 6 |
| KMS customer-managed key | $1 / month per key | EKS secrets encryption |
| Secrets Manager secret | $0.40 / month | Day 6 |
| AWS-managed Argo CD (EKS Capability), for comparison | $0.001665 / h per Argo CD Application | Discussed on Day 12. We self-host instead |
| S3 state bucket, IAM, a single AWS Budget, GitHub Actions on a public repo | ~$0 | |

## Estimate per session

| Session | Running | ~ $ / h | Session cost |
|---|---|---|---|
| Day 0 | 1 × `t3.micro` + 1 public IP | $0.017 | ~$0.05 |
| Days 3–4 | NAT gateway + its public IP | $0.055 | ~$0.15 each |
| Day 5 | NAT + ALB + 2 × `t3.micro` | $0.13 | ~$0.30 |
| Day 6 | RDS + storage | $0.025 | ~$0.05 |
| Days 7–10, 17 | dev environment re-applied for CI and Terragrunt work | ~$0.06 | ~$0.15 each |
| Day 7 extra | Transit Gateway with 2 attached VPCs + 2 × `t3.micro` to test traffic, for ~2h | +$0.13 | +~$0.27 |
| Days 11–16 (EKS) | control plane, NAT, 2 × `t4g.medium` system nodes, 1 spot node, ALB, about 3 public IPs, plus about 3 GB of NAT traffic | **~$0.29** | **~$0.90–1.00** each (3h) |
| Day 16 extra | a second cluster with its system nodes, for ~2h | +$0.18 | +~$0.40 |

**Expected total: about $10–13** for the whole program, assuming we destroy after every session. The leftover KMS keys and NAT traffic make up the rest.

## Guardrails

- **Budget alarms** go up on Day 1, in Terraform: one alert when the *forecast* passes $20, another when *actual* spend passes $40.
- **Every session ends** with `terraform destroy` and then the leftover check below.
- **Before each apply**, Claude states the price of any new billable resource.

## Cost traps (the expensive mistakes)

| Trap | What it costs | How to avoid it |
|---|---|---|
| Leaving EKS running overnight | ~$4 per night, ~$14 for a weekend | Destroy at the end of every session |
| A cluster version that has reached extended support | 6× the control-plane price | Day 11 starts one version behind, still inside standard support |
| ALB created by the LB controller from an `Ingress` | It isn't in Terraform state, so `destroy` leaves it running **and** the VPC deletion hangs | Delete Argo CD apps and Ingresses before destroying the cluster |
| EBS volumes created by PVCs | Orphaned disks keep billing | Leftover check: `volumes` |
| NAT gateway forgotten after the VPC labs | ~$40 / month | Leftover check: `nat` |
| Transit Gateway attachments forgotten after Day 7 | ~$40 / month for each VPC | Leftover check: `transit-gateway` |
| Idle Elastic IP | ~$3.60 / month each | Leftover check: `eips` |
| RDS final snapshot | Snapshot storage keeps billing | `skip_final_snapshot = true` in labs only |

## Leftover check (run at the end of every session)

Every command should print `[]`.

```bash
export AWS_PROFILE=terraform AWS_REGION=il-central-1
aws eks list-clusters --query "clusters"
aws ec2 describe-instances --filters "Name=instance-state-name,Values=pending,running,stopping,stopped" --query "Reservations[].Instances[].InstanceId"
aws ec2 describe-nat-gateways --filter "Name=state,Values=pending,available" --query "NatGateways[].NatGatewayId"
aws ec2 describe-transit-gateway-attachments --filters "Name=state,Values=pending,available" --query "TransitGatewayAttachments[].TransitGatewayAttachmentId"
aws elbv2 describe-load-balancers --query "LoadBalancers[].LoadBalancerName"
aws ec2 describe-addresses --query "Addresses[].PublicIp"
aws ec2 describe-volumes --filters "Name=status,Values=available" --query "Volumes[].VolumeId"
aws rds describe-db-instances --query "DBInstances[].DBInstanceIdentifier"
aws rds describe-db-snapshots --snapshot-type manual --query "DBSnapshots[].DBSnapshotIdentifier"
```
