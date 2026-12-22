# Incident drills

You do not rise to the occasion at 2am; you fall to the level of your
rehearsal. These drills break the platform on purpose, in a safe place
(kind or the dev overlay), so the diagnosis commands are muscle memory
before they are needed for real.

Run them against a local kind cluster:

```bash
make kind-up
make deploy-dev
```

## Drill 1: Bad image tag (ImagePullBackOff + rollback)

**Script:** `scripts/drill-bad-image.sh` - also runs in CI on every push.

**What happens:** the new ReplicaSet cannot pull
`release-reliability-platform:does-not-exist`. Because the Deployment uses
`maxUnavailable: 0`, the old pods keep serving the whole time. The rollout
stalls; it does not take the service down.

**Alert that fires (cluster):** `PodImagePullBackOff`, then
`DeploymentReplicasUnavailable` if you leave it.

**Fix:** `scripts/rollback.sh`, or correct the tag. Runbook:
[imagepullbackoff.md](runbooks/imagepullbackoff.md),
[failed-rollout-rollback.md](runbooks/failed-rollout-rollback.md).

**Lesson:** a typo'd tag should be an embarrassment, not an outage. The
rollout strategy is what decides which one it is.

## Drill 2: CrashLoopBackOff

**Script:** `scripts/drill-crashloop.sh` (asks before it breaks anything).

**What happens:** the container command is patched to `exit 1`. Kubernetes
restarts it with exponential backoff; `kubectl get pods` shows
`CrashLoopBackOff` and a climbing restart count.

**Alert that fires (cluster):** `PodCrashLooping`.

**Diagnosis to practise:**

```bash
kubectl -n release-reliability get pods
kubectl -n release-reliability describe pod <pod>        # events, exit code
kubectl -n release-reliability logs <pod> --previous     # the crash output
```

**Fix:** roll back, then fix the cause. Runbook:
[crashloopbackoff.md](runbooks/crashloopbackoff.md).

## Drill 3: Target down (monitoring)

**Setup:** `make monitoring-up`, open Grafana at <http://localhost:3000>,
then stop the app:

```bash
docker compose -f monitoring/docker-compose.yml stop app
```

**What happens:** within ~1 minute Prometheus marks the target down,
`TargetDown` fires (critical), Alertmanager groups it and inhibits the
lesser warnings for the same instance. Grafana's "App target up" panel
goes red.

**Fix:** `docker compose -f monitoring/docker-compose.yml start app` and
watch the alert resolve. Runbook:
[alert-target-down.md](runbooks/alert-target-down.md).

**Lesson:** if you have never seen your own alert fire, you do not have
alerting - you have a config file and a hope.

## Drill 4: Config backup and restore

```bash
scripts/backup-config.sh
# ...change something in k8s/overlays/dev, deploy it, regret it...
scripts/restore-config.sh backups/<timestamp> dev
```

**Lesson:** restore is a procedure you test, not a folder you trust.

## After every drill

Write three lines: what broke, what the alert said, what you did. That
habit, scaled up, is a postmortem culture.
