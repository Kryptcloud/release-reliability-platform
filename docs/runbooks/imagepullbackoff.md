# Runbook: ImagePullBackOff / ErrImagePull

**Alert:** `PodImagePullBackOff` · **Severity:** warning (critical if the
rollout is blocked and capacity is dropping)

## Symptoms

- Pods stuck in `ImagePullBackOff` or `ErrImagePull`, never starting.
- Rollout stalls; old ReplicaSet keeps serving if `maxUnavailable: 0`.

## Diagnosis

```bash
kubectl -n release-reliability get pods
kubectl -n release-reliability describe pod <pod>
```

The Events section gives the registry's exact answer. Read it before
guessing:

| Event message | Meaning |
|---|---|
| `manifest unknown` / `not found` | The tag does not exist. Typo, or the release workflow never published it. |
| `unauthorized` / `denied` | Private image, missing/expired `imagePullSecrets`, or GHCR package still set to private. |
| `i/o timeout` / DNS errors | Node cannot reach the registry: NAT, DNS, or registry outage. |
| `no space left on device` | Node disk full of old images. Check node pressure. |

## Fix

- **Wrong tag:** correct it in the overlay (`k8s/overlays/<env>/kustomization.yaml`)
  in a PR, or immediately with
  `kubectl -n release-reliability set image deployment/release-reliability app=<correct-image>`
  and then make git match.
- **Private GHCR package:** after the first publish, set the package
  visibility to public (GitHub → Packages → package settings), or create
  an `imagePullSecret` and reference it in the Deployment.
- **Registry/network:** check node egress (NAT gateway, security groups);
  if the registry is down, wait - existing pods keep running, only new
  pulls fail.
- **Blocked rollout hurting capacity:** `scripts/rollback.sh`.

## Prevention

- CI builds the image on every PR and the release workflow publishes on
  merge/tag, so tags in overlays always correspond to a real build.
- Prod pins an exact release tag; only dev tracks `latest`.
- ECR alternative uses immutable tags + scan-on-push (`terraform/aws/ecr.tf`).
- Practise with `scripts/drill-bad-image.sh` (also runs in CI).
