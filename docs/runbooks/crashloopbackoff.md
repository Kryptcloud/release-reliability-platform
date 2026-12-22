# Runbook: CrashLoopBackOff

**Alert:** `PodCrashLooping` · **Severity:** critical

## Symptoms

- `kubectl get pods` shows `CrashLoopBackOff`, restart count climbing.
- New pods never become Ready; if it is a fresh deploy, the rollout stalls
  (old pods keep serving thanks to `maxUnavailable: 0`).

## First decision

Did this start right after a deploy or config change? If yes and users are
affected, **roll back first, debug second**:

```bash
scripts/rollback.sh
```

A working old version beats a broken new one every time.

## Diagnosis

```bash
kubectl -n release-reliability get pods
kubectl -n release-reliability describe pod <pod>
kubectl -n release-reliability logs <pod> --previous
kubectl -n release-reliability logs <pod>
```

Read in this order:

1. **`--previous` logs** - the output of the crashed container. This is
   where the actual error lives (bad config, missing file, permission
   denied, port already in use).
2. **Events in `describe`** - exit code and reason. `OOMKilled` (137)
   means memory limits; `Error` (1) means the process itself failed.
3. **Probes** - a liveness probe pointing at the wrong path/port kills
   healthy containers in a loop that looks exactly like a crash.

## Common root causes

| Cause | Tell-tale sign | Fix |
|---|---|---|
| Bad config / env var | App error in `--previous` logs at startup | Fix ConfigMap, redeploy |
| OOMKilled | Exit 137, `OOMKilled` in describe | Raise memory limit/requests, check for leaks |
| Liveness probe too strict | Container healthy in logs, killed anyway | Fix probe path/timing; separate liveness from readiness |
| Permission / read-only fs | "permission denied" writing pid/temp files | Write to `/tmp` emptyDir only (see `app/nginx.conf`) |
| Missing dependency | Connection refused to DB/API at boot | Check the dependency; add startup retry or init ordering |

## Fix

1. Roll back if a deploy triggered it (`scripts/rollback.sh`).
2. Fix the root cause in git - never `kubectl edit` a live Deployment and
   call it done; the next deploy will silently undo your fix.
3. Redeploy with `scripts/deploy.sh dev` and watch the rollout.

## Prevention

- CI kind smoke test deploys every change before merge.
- Readiness and liveness probes are separate endpoints with sane timing.
- Resource requests/limits are set, so OOM behaviour is predictable.
- Practise with `scripts/drill-crashloop.sh`.
