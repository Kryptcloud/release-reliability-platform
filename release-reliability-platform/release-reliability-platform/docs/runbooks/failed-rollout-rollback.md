# Runbook: Failed rollout - roll back safely

**Alerts:** `DeploymentReplicasUnavailable`, `HighHttp5xxRate` ·
**Severity:** critical

## Symptoms

- `kubectl rollout status` hangs or times out.
- New pods not Ready, 5xx rate climbing after a deploy, or users reporting
  errors that started with the release.

## The rule

**If a deploy caused it, undo the deploy.** Debugging a broken release
while it serves traffic is how a 5-minute incident becomes a 2-hour one.
You can always re-deploy the fix; you cannot un-serve errors.

## Roll back

```bash
scripts/rollback.sh
```

Which is:

```bash
kubectl -n release-reliability rollout history deployment/release-reliability
kubectl -n release-reliability rollout undo deployment/release-reliability
kubectl -n release-reliability rollout status deployment/release-reliability --timeout=180s
scripts/smoke-test.sh
```

Need a specific older revision, not just the previous one?

```bash
kubectl -n release-reliability rollout undo deployment/release-reliability --to-revision=<n>
```

`revisionHistoryLimit: 5` on the Deployment is what keeps those revisions
available. Do not lower it to "clean up".

## Then make git match reality

A cluster rollback that git does not know about will be overwritten by the
next deploy. Immediately after stabilising:

1. Revert the image-tag bump PR (prod) or fix the tag in the overlay.
2. Open an issue/postmortem note: what shipped, what broke, what the
   alert said, how long rollback took.
3. Add the missing test that would have caught it - usually a smoke-test
   assertion or a CI check.

## Why the service survives a bad rollout here

- `maxUnavailable: 0` - healthy pods are never removed before replacements
  are Ready.
- Readiness probes keep broken pods out of the Service endpoints.
- PDB keeps voluntary disruptions from draining below safe capacity.
- CI rehearses exactly this: deploy a bad tag into kind, verify the
  service stays up, roll back, verify health (`.github/workflows/ci.yml`).

## Prevention

- Small, frequent releases; prod promotes a pinned tag via reviewed PR.
- Watch `HighHttp5xxRate` and p95 latency for 15 minutes after each prod
  promotion. The deploy is not done when the rollout finishes; it is done
  when the graphs stay boring.
