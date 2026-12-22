# Architecture

## The problem this platform solves

Releases break production in boring, predictable ways: a bad image tag, a
config typo, a pod that never becomes ready, a deploy nobody can undo at
2am because nobody wrote down how. The fix is not heroics. The fix is a
delivery path where the safe thing is the default thing:

1. Every change is built, scanned and validated in CI before it can merge.
2. Deployments roll out without dropping healthy pods (`maxUnavailable: 0`).
3. Probes separate "alive" from "ready for traffic".
4. Prometheus watches the service and alerts with a runbook attached.
5. Rollback is one tested command, rehearsed in CI on every push.

The workload itself (nginx serving a static status page) is deliberately
trivial. The platform around it is the product.

## Diagram

```mermaid
flowchart LR
    Dev["Developer"] -->|push / PR| GH["GitHub"]
    GH --> CI["GitHub Actions CI<br/>lint · build · Trivy scan<br/>kustomize + kubeconform<br/>terraform validate"]
    CI --> Kind["kind smoke test<br/>deploy · curl · bad release<br/>rollback drill"]
    GH -->|merge to main / tag| Rel["Release workflow"]
    Rel --> GHCR["GHCR image<br/>ghcr.io/kryptcloud/<br/>release-reliability-platform"]
    GHCR --> K8s["Kubernetes (kind locally,<br/>EKS via Terraform)"]
    subgraph K8sBox["namespace: release-reliability"]
        Ing["Ingress"] --> Svc["Service"]
        Svc --> Pods["Deployment pods<br/>probes · HPA · PDB<br/>NetworkPolicy · non-root"]
    end
    K8s --> K8sBox
    Pods -->|/stub_status| Exp["nginx-exporter"]
    Exp --> Prom["Prometheus<br/>alert rules"]
    Prom --> AM["Alertmanager<br/>routing + inhibition"]
    Prom --> Graf["Grafana<br/>provisioned dashboard"]
    TF["Terraform (validate-only)<br/>VPC · EKS · ECR · IAM/IRSA"] -.->|provisions when funded| K8s
```

## Components

| Layer | Choice | Why |
|---|---|---|
| Workload | `nginx:1.27-alpine`, static page, uid 101, port 8080 | Boring on purpose; the DevOps layer is the deliverable |
| Image | GHCR, published by GitHub Actions with `GITHUB_TOKEN` | No stored registry credentials; tags: `latest`, short SHA, semver |
| Kubernetes | Kustomize base + dev/prod overlays | One base, reviewed diffs per environment; prod pins a release tag |
| Safety | Probes, `maxUnavailable: 0`, PDB, HPA, NetworkPolicy, read-only root fs, drop ALL caps | Bad releases stall instead of taking the service down |
| Monitoring | Prometheus + Grafana + Alertmanager (compose locally) | Same rules/dashboard move to kube-prometheus-stack in a cluster |
| IaC | Terraform for VPC/EKS/ECR/IAM | Validated in CI, **not applied** - see `terraform/aws/README.md` |
| Ops | `scripts/` + `docs/runbooks/` | Deploy, rollback, smoke test, backup/restore, incident drills |

## Environments

| | dev overlay | prod overlay |
|---|---|---|
| Replicas | 1 | 3 |
| Image tag | `latest` (pull policy `Always`) | pinned release (`0.1.0`) |
| Resources | 25m/32Mi requests | 100m/128Mi requests |
| HPA | 1-3 | 3-10 |
| PDB | `minAvailable: 0` | `minAvailable: 2` |
| Config | `APP_ENV=dev`, debug logs | `APP_ENV=prod`, info logs |

Promoting a release is a PR that bumps the prod image tag. Reverting that
PR is a rollback with a paper trail.

## What is intentionally not here (yet)

- **ArgoCD / GitOps sync** - the manifests are ready for it; it is the
  next roadmap item, not a claim.
- **A live AWS deployment** - Terraform is validated, not applied.
  EKS costs real money (~$130+/month floor); see the cost table in
  `terraform/aws/README.md`.
- **Application code** - I am a DevOps engineer, not a backend developer,
  and this repo does not pretend otherwise. Any containerised service can
  drop into this platform by changing the image and probes.
