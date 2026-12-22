# Terraform: AWS (VPC + EKS + ECR)

Infrastructure as code for running the Release Reliability Platform on AWS:
a VPC with public/private subnets, an EKS cluster with a managed node
group, an ECR repository with immutable tags and scan-on-push, IAM roles
for the cluster and nodes, and a worked IRSA example scoped to this app's
ServiceAccount.

## Honest status: validated, not applied

This code is **not currently applied to any AWS account**. There is no
live cluster behind this repo, and this README will not pretend otherwise.

What *is* true, and checked by CI on every push:

```bash
terraform fmt -check -recursive
terraform init -backend=false
terraform validate
```

That proves the code is syntactically valid, internally consistent, and
matches the AWS provider schema. It does not prove an apply would succeed
in a specific account (quotas, permissions and service limits only show up
at plan/apply time), and no `plan` output is claimed here because a plan
needs real AWS credentials.

## Cost warning before any apply

EKS is not free-tier friendly. Rough monthly floor in `eu-west-1`:

| Item | Approx. cost |
|---|---|
| EKS control plane | ~$73/month |
| 2 × t3.medium nodes | ~$60/month |
| NAT gateway (if enabled) | ~$32/month each + data |
| EBS, logs, data transfer | a few dollars and up |

Budget **$130+/month** before the first pod serves traffic. That is
exactly why `enable_nat_gateway` defaults to `false` (nodes then run in
public subnets behind security groups) and why this stack is
validate-only in this project. For a real production workload, enable
NAT, move nodes private, and restrict
`cluster_endpoint_public_access_cidrs` to your own IP or VPN.

## Layout

| File | What it builds |
|---|---|
| `versions.tf` | Terraform + provider pins, remote-state note |
| `providers.tf` | AWS provider, default tags |
| `variables.tf` | Every knob, with validation and cost notes |
| `vpc.tf` | VPC, IGW, public/private subnets, route tables, optional NAT |
| `eks.tf` | EKS cluster, KMS secrets encryption, managed node group |
| `iam.tf` | Cluster/node roles, OIDC provider, IRSA example |
| `ecr.tf` | ECR repo (immutable tags, scan-on-push, lifecycle policy) |
| `outputs.tf` | Cluster name/endpoint, ECR URL, kubeconfig command |
| `backend.tf.example` | S3 + DynamoDB remote state, to enable before real use |
| `terraform.tfvars.example` | Example variable overrides |

## If you do apply it

```bash
cd terraform/aws
cp terraform.tfvars.example terraform.tfvars   # edit first
cp backend.tf.example backend.tf               # set up remote state first
terraform init
terraform plan    # read every line of this
terraform apply
aws eks update-kubeconfig --name release-reliability-dev --region eu-west-1
kubectl apply -k ../../k8s/overlays/dev
```

Then install ingress-nginx and kube-prometheus-stack so the Ingress and
the cluster alert rules in `monitoring/prometheus/rules/alerts.yml` have
something real to work with. And set a billing alarm before you do any
of it. Seriously - the billing alarm is step zero.
