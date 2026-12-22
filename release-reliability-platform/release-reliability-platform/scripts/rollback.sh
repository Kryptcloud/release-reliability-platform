#!/usr/bin/env bash
set -euo pipefail
# Roll the Deployment back to its previous revision and verify health.
#
# Usage:
#   scripts/rollback.sh [namespace] [deployment]
#
# This is the 2am command. It does three things and nothing clever:
# shows history, undoes the last rollout, waits, and smoke-tests.

NAMESPACE="${1:-release-reliability}"
DEPLOYMENT="${2:-release-reliability}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

command -v kubectl >/dev/null 2>&1 || { echo "error: kubectl not found" >&2; exit 1; }

echo "==> Rollout history"
kubectl -n "${NAMESPACE}" rollout history "deployment/${DEPLOYMENT}"

echo "==> Rolling back to the previous revision"
kubectl -n "${NAMESPACE}" rollout undo "deployment/${DEPLOYMENT}"

echo "==> Waiting for rollback rollout"
kubectl -n "${NAMESPACE}" rollout status "deployment/${DEPLOYMENT}" --timeout=180s

echo "==> Running smoke test"
"${SCRIPT_DIR}/smoke-test.sh" "${NAMESPACE}"

echo "Rollback complete. Now write down what broke while you still remember."
