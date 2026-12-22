# Release Reliability Platform

[![CI](https://github.com/Kryptcloud/release-reliability-platform/actions/workflows/ci.yml/badge.svg)](https://github.com/Kryptcloud/release-reliability-platform/actions/workflows/ci.yml)
[![Release image](https://github.com/Kryptcloud/release-reliability-platform/actions/workflows/release.yml/badge.svg)](https://github.com/Kryptcloud/release-reliability-platform/actions/workflows/release.yml)

**Safe releases, fast rollback, and alerts that tell you what to do - for
teams who cannot afford a 2am outage.**

Most production incidents are not exotic. A bad image tag. A config typo.
A pod that never becomes ready. A deploy nobody can undo because the
rollback steps live in one person's head. Each one costs downtime,
customers, and sleep - and each one is preventable with a delivery
platform where the safe path is the default path.

This repo is that platform, built end to end:

- **CI that proves it before merge** - lint, image build, Trivy scan,
  Kustomize rendering, schema validation, Terraform validation, and a
  **kind smoke test that deploys the app, breaks the release on purpose,
  and rolls it back** on every push.
- **Kubernetes that survives bad releases** - probes, `maxUnavailable: 0`
  rollouts, HPA, PodDisruptionBudget, NetworkPolicy, non-root containers
  with read-only root filesystems, dev/prod Kustomize overlays.
- **Monitoring with runbooks attached** - Prometheus alert rules,
  Alertmanager routing with inhibition, a provisioned Grafana dashboard.
  Every alert links to the runbook that says what to do next.
- **Terraform for AWS** - VPC, EKS, ECR, IAM/IRSA. Validated in CI,
  honestly **not applied** (see [Honest scope](#honest-scope)).
- **Operations you can rehearse** - deploy/rollback/smoke/backup scripts
  and incident drills that break things on purpose so 2am is boring.

The workload is deliberately trivial (nginx serving a static status page).
I am a DevOps engineer, not a backend developer, and this project does not
pretend otherwise: **the platform is the product.** Any containerised
service can drop into it by changing the image and the probes.

Built by **Fidelis Adibe**, AWS DevOps engineer based in Nigeria -
[LinkedIn](https://www.linkedin.com/in/kryptcloud/) ·
[GitHub](https://github.com/Kryptcloud)

## Architecture

```mermaid
flowchart LR
    Dev["Developer"] -->|push / PR| GH["GitHub"]
    GH --> CI["GitHub Actions CI<br/>lint · build · Trivy<br/>kustomize + kubeconform<br/>terraform validate"]
    CI --> Kind["kind smoke test<br/>deploy · curl · bad release<br/>rollback drill"]
    GH -->|merge / tag| Rel["Release workflow"]
    Rel --> GHCR["GHCR image"]
    GHCR --> K8s["Kubernetes<br/>kind locally · EKS via Terraform"]
    K8s --> Pods["Pods: probes · HPA · PDB<br/>NetworkPolicy · non-root"]
    Pods --> Prom["Prometheus + alerts"]
    Prom --> AM["Alertmanager"]
    Prom --> Graf["Grafana dashboard"]
    TF["Terraform (validate-only)<br/>VPC · EKS · ECR · IRSA"] -.-> K8s
```

Full write-up: [docs/architecture.md](docs/architecture.md)

## Quickstart (local Kubernetes, ~5 minutes)

Prerequisites: Docker, [kind](https://kind.sigs.k8s.io/), kubectl.

```bash
git clone https://github.com/Kryptcloud/release-reliability-platform.git
cd release-reliability-platform

make kind-up        # create kind cluster + build + load the image
make deploy-dev     # apply dev overlay, wait for rollout, smoke-test
make smoke          # curl /healthz, /readyz and / via port-forward
```

No Make? The same thing by hand:

```bash
kind create cluster --name rrp
docker build -t release-reliability-platform:local ./app
kind load docker-image release-reliability-platform:local --name rrp
kubectl apply -k k8s/overlays/dev
kubectl -n release-reliability set image deployment/release-reliability \
  app=release-reliability-platform:local
kubectl -n release-reliability rollout status deployment/release-reliability
scripts/smoke-test.sh
```

Then break it on purpose and fix it - that is the point of the platform:

```bash
scripts/drill-bad-image.sh    # bad tag stalls, service stays up, rollback
scripts/drill-crashloop.sh    # CrashLoopBackOff diagnosis practice
make kind-down                # clean up
```

## Quickstart (monitoring stack)

Prerequisites: Docker with Compose.

```bash
make monitoring-up
```

| Service | URL | Notes |
|---|---|---|
| App | <http://localhost:8080> | status page + `/healthz` |
| Grafana | <http://localhost:3000> | `admin` / `$GRAFANA_ADMIN_PASSWORD` (default `admin` - change it) |
| Prometheus | <http://localhost:9090> | targets, rules, alerts |
| Alertmanager | <http://localhost:9093> | placeholder receiver - replace before real use |

Try the alert drill: `docker compose -f monitoring/docker-compose.yml stop app`
and watch `TargetDown` fire, then start it and watch it resolve.
More drills: [docs/incident-drills.md](docs/incident-drills.md).

## What this proves

| Skill | Evidence in this repo |
|---|---|
| CI/CD (GitHub Actions) | `.github/workflows/ci.yml` - 4 jobs: lint, build+scan, manifest/Terraform validation, kind deploy + rollback drill |
| Container security | `app/Dockerfile` - pinned base, non-root uid 101, healthcheck; Trivy scan in CI |
| Kubernetes | `k8s/base` - probes, resources, securityContext, HPA, PDB, NetworkPolicy, ServiceAccount with no token |
| Kustomize | `k8s/overlays/dev` vs `prod` - replicas, resources, image pinning strategy per environment |
| Safe rollouts & rollback | `maxUnavailable: 0`, `revisionHistoryLimit: 5`, `scripts/rollback.sh`, drill rehearsed in CI |
| Prometheus / Grafana / Alertmanager | `monitoring/` - scrape config, 8 alert rules, inhibition, provisioned dashboard |
| Terraform (AWS) | `terraform/aws/` - VPC, EKS, ECR, IAM + IRSA, remote-state example, cost-aware defaults |
| Incident response | `docs/runbooks/` - symptoms → diagnosis commands → root cause → fix → prevention |
| Shell scripting | `scripts/` - `set -euo pipefail`, shellcheck-clean, enforced in CI |
| Honest engineering | This README: what runs, what is validated-only, what is roadmap |

## Repository structure

```text
.
├── app/                    # nginx workload: Dockerfile, config, status page
├── k8s/
│   ├── base/               # namespace, deployment, service, ingress,
│   │                       # HPA, PDB, NetworkPolicy, ConfigMap, SA
│   └── overlays/
│       ├── dev/            # 1 replica, tracks latest image
│       └── prod/           # 3 replicas, pinned release tag
├── monitoring/
│   ├── docker-compose.yml  # app + exporter + Prometheus/Grafana/Alertmanager
│   ├── prometheus/         # scrape config + alert rules
│   ├── alertmanager/       # routing (placeholder receiver - replace me)
│   └── grafana/            # provisioned datasource + dashboard JSON
├── terraform/aws/          # VPC, EKS, ECR, IAM/IRSA (validate-only)
├── scripts/                # deploy, rollback, smoke, backup/restore, drills
├── docs/
│   ├── architecture.md
│   ├── incident-drills.md
│   └── runbooks/           # crashloop, imagepull, rollback, target-down
├── .github/workflows/      # ci.yml (prove it) + release.yml (publish GHCR)
└── Makefile                # make help
```

## How releases work

1. Open a PR. CI lints, builds, scans, renders both overlays, validates
   schemas and Terraform, then deploys to kind and rehearses a rollback.
2. Merge to `main`. The release workflow publishes
   `ghcr.io/kryptcloud/release-reliability-platform` (`latest` + short SHA;
   semver tags on `v*.*.*`) using the built-in `GITHUB_TOKEN` - no stored
   registry credentials. After the first publish, set the GHCR package
   visibility to public so clusters can pull without secrets.
3. Dev tracks `latest`. Prod is promoted by a reviewed PR bumping the
   pinned tag in `k8s/overlays/prod/kustomization.yaml`. That diff is the
   deployment record; reverting it is a rollback with a paper trail.
4. If anything looks wrong: `scripts/rollback.sh` first, debug second.

## Honest scope

What is real today:

- The image builds, the manifests render and schema-validate, the dev
  overlay runs in kind, serves traffic, survives a bad release and rolls
  back - all proven by CI on every push, not just claimed here.
- The monitoring stack runs locally with `docker compose`; the
  `TargetDown` drill fires and resolves for real.
- Terraform passes `fmt -check`, `init -backend=false` and `validate`
  in CI.

What is **not** claimed:

- **No live AWS deployment.** The Terraform is validated, not applied.
  EKS has a real cost floor (~$130+/month with nodes); the code and the
  cost breakdown are in [terraform/aws/README.md](terraform/aws/README.md)
  ready for when it is funded. Applying it is a budget decision, and this
  repo treats it like one.
- **Cluster alert rules need cluster metrics.** Rules for pod restarts,
  5xx rate and latency target kube-state-metrics and ingress-nginx
  metrics (kube-prometheus-stack provides both on EKS). They are dormant
  in the local compose stack by design, and the rules file says so.
- **Alertmanager receiver is a placeholder.** Replace the example webhook
  with Slack/PagerDuty via secrets before relying on it.
- **Ingress hostnames are examples** (`release.example.com`). Real domain
  + TLS (cert-manager) come with a real deployment.

## Roadmap

- [ ] ArgoCD GitOps sync for dev/prod overlays (manifests are ready)
- [ ] kube-prometheus-stack values for the cluster-side monitoring
- [ ] Apply Terraform to AWS when funded; publish the real cost + screenshots
- [ ] cert-manager + real domain + TLS on the prod Ingress
- [ ] Tighten Trivy to a failing gate once base-image CVEs are clean
- [ ] Progressive delivery (Argo Rollouts canary) once GitOps is in

## About

I build the delivery and reliability layer that lets teams ship without
fear: CI/CD pipelines, Kubernetes platforms, Terraform, and monitoring
that pages with a runbook instead of a mystery. Open to remote junior
DevOps roles.

**Fidelis Adibe** - Nigeria ·
[LinkedIn](https://www.linkedin.com/in/kryptcloud/) ·
[GitHub](https://github.com/Kryptcloud)

## License

[MIT](LICENSE)
