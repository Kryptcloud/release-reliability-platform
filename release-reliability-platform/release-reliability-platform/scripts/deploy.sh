#!/usr/bin/env bash
set -euo pipefail
# Deploy an overlay and wait for the rollout to be healthy.
#
# Usage:
#   scripts/deploy.sh [dev|prod] [image]
#
# Examples:
#   scripts/deploy.sh dev
#   scripts/deploy.sh dev release-reliability-platform:local
#   scripts/deploy.sh prod
#
# With no image argument the overlay's pinned image is used. With an
# image argument it is set on the Deployment after apply (this is how
# the kind quickstart runs a locally built image).

OVERLAY="${1:-dev}"
IMAGE="${2:-}"
NAMESPACE="release-reliability"
DEPLOYMENT="release-reliability"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

case "${OVERLAY}" in
  dev|prod) ;;
  *)
    echo "error: overlay must be 'dev' or 'prod' (got '${OVERLAY}')" >&2
    exit 1
    ;;
esac

command -v kubectl >/dev/null 2>&1 || { echo "error: kubectl not found" >&2; exit 1; }

echo "==> Applying k8s/overlays/${OVERLAY}"
kubectl apply -k "${REPO_ROOT}/k8s/overlays/${OVERLAY}"

if [[ -n "${IMAGE}" ]]; then
  echo "==> Setting image to ${IMAGE}"
  kubectl -n "${NAMESPACE}" set image "deployment/${DEPLOYMENT}" "app=${IMAGE}"
fi

echo "==> Waiting for rollout"
kubectl -n "${NAMESPACE}" rollout status "deployment/${DEPLOYMENT}" --timeout=180s

echo "==> Running smoke test"
"${SCRIPT_DIR}/smoke-test.sh" "${NAMESPACE}"

echo "Deploy of '${OVERLAY}' complete."
