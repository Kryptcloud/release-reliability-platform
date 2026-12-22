# Runbook: Alert - TargetDown

**Alert:** `TargetDown` · **Severity:** critical
**Expression:** `up{job="release-reliability-app"} == 0` for 1m

## What it means

Prometheus cannot scrape the app's metrics exporter. Either the app is
down, the exporter is down, or the network path between them is broken.
It does **not** automatically mean users are affected - check that first,
because it decides how fast you move.

## Triage (2 minutes)

1. **Are users affected?**

   ```bash
   scripts/smoke-test.sh
   curl -fsS http://localhost:8080/healthz   # local compose stack
   ```

2. **What does Prometheus see?** Open <http://localhost:9090/targets> -
   the error column says connection refused, timeout, or DNS failure.
   Those are three different incidents.

3. **What is actually running?**

   ```bash
   # Kubernetes
   kubectl -n release-reliability get pods
   kubectl -n release-reliability logs deployment/release-reliability

   # Local compose stack
   docker compose -f monitoring/docker-compose.yml ps
   docker compose -f monitoring/docker-compose.yml logs app nginx-exporter
   ```

## Common root causes

| Cause | Sign | Fix |
|---|---|---|
| App crashed / crash-looping | Pods not Ready, restarts climbing | [crashloopbackoff.md](crashloopbackoff.md) |
| Exporter down, app fine | `/healthz` OK, scrape target refused | Restart exporter; users unaffected, fix calmly |
| Bad deploy | Started with a rollout | [failed-rollout-rollback.md](failed-rollout-rollback.md) |
| NetworkPolicy blocking scrape | Timeouts after a policy change | Allow the `monitoring` namespace (see `k8s/base/networkpolicy.yaml`) |
| Node / host down | Everything on one node unreachable | Reschedule; check node status and capacity |

## Fix and verify

Fix the cause, then verify in this order: app health endpoint → Prometheus
target UP → alert resolved in Alertmanager → Grafana "App target up" panel
green. Do not silence the alert to make the dashboard pretty; silences are
for known maintenance, with an expiry and a comment.

## Prevention

- The alert inhibits lesser warnings for the same instance, so one outage
  pages once.
- Practise locally: `make monitoring-up`, stop the app container, watch
  the alert fire and resolve (docs/incident-drills.md, Drill 3).
- Replace the placeholder Alertmanager receiver with a real Slack/PagerDuty
  webhook via secrets before relying on this anywhere real.
