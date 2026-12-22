#!/usr/bin/env bash
set -euo pipefail
# Smoke-test the running Service via port-forward.
#
# Usage:
#   scripts/smoke-test.sh [namespace] [service] [local-port]
#
# Checks /healthz, /readyz and that / serves the expected page.
# Port-forward is used on purpose: it works in kind, in CI and on EKS
# without depending on DNS, ingress or a load balancer being ready.

NAMESPACE="${1:-release-reliability}"
SERVICE="${2:-release-reliability}"
LOCAL_PORT="${3:-18080}"
BASE_URL="http://127.0.0.1:${LOCAL_PORT}"
PF_LOG="$(mktemp)"

command -v kubectl >/dev/null 2>&1 || { echo "error: kubectl not found" >&2; exit 1; }
command -v curl >/dev/null 2>&1 || { echo "error: curl not found" >&2; exit 1; }

kubectl -n "${NAMESPACE}" port-forward "svc/${SERVICE}" "${LOCAL_PORT}:80" \
  >"${PF_LOG}" 2>&1 &
PF_PID=$!

cleanup() {
  kill "${PF_PID}" 2>/dev/null || true
  rm -f "${PF_LOG}"
}
trap cleanup EXIT

echo "==> Waiting for ${BASE_URL}/healthz"
healthy="false"
for _ in $(seq 1 30); do
  if curl -fsS "${BASE_URL}/healthz" >/dev/null 2>&1; then
    healthy="true"
    break
  fi
  sleep 2
done

if [[ "${healthy}" != "true" ]]; then
  echo "error: /healthz never returned success" >&2
  cat "${PF_LOG}" >&2 || true
  kubectl -n "${NAMESPACE}" get pods >&2 || true
  exit 1
fi

echo "==> Checking /readyz"
curl -fsS "${BASE_URL}/readyz" >/dev/null

echo "==> Checking / serves the status page"
body="$(curl -fsS "${BASE_URL}/")"
grep -qi "Release Reliability" <<<"${body}"

echo "Smoke test passed (${NAMESPACE}/${SERVICE} on port ${LOCAL_PORT})."
