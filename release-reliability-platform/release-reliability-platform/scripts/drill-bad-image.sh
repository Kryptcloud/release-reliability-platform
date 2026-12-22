#!/usr/bin/env bash
set -euo pipefail
# Incident drill: deploy a bad image tag, watch the rollout stall
# without taking the service down, then roll back.
#
# Usage:
#   scripts/drill-bad-image.sh [namespace]
#
# Safe by design: maxUnavailable=0 keeps old pods serving while the new
# ReplicaSet fails to pull. This exact drill also runs in CI on kind.
# See docs/incident-drills.md.

NAMESPACE="${1:-release-reliability}"
DEPLOYMENT="release-reliability"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

command -v kubectl >/dev/null 2>&1 || { echo "error: kubectl not found" >&2; exit 1; }

echo "==> Current pods"
kubectl -n "${NAMESPACE}" get pods

echo "==> Deploying a deliberately broken image tag"
kubectl -n "${NAMESPACE}" set image "deployment/${DEPLOYMENT}" \
  "app=release-reliability-platform:does-not-exist"

echo "==> Waiting 45s for the failure to show up (ImagePullBackOff)"
sleep 45
kubectl -n "${NAMESPACE}" get pods
kubectl -n "${NAMESPACE}" describe pods | grep -A3 -i "failed" || true

echo "==> The service should still answer - checking"
"${SCRIPT_DIR}/smoke-test.sh" "${NAMESPACE}"

echo "==> Rolling back"
"${SCRIPT_DIR}/rollback.sh" "${NAMESPACE}" "${DEPLOYMENT}"

echo "Drill complete: bad release blocked, service stayed up, rollback clean."
