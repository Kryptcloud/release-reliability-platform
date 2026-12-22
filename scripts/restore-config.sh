#!/usr/bin/env bash
set -euo pipefail
# Restore desired state from a backup created by backup-config.sh.
#
# Usage:
#   scripts/restore-config.sh <backup-dir> [dev|prod]
#
# Applies the backed-up overlay and waits for a healthy rollout.
# Review the diff against current git state before running this in
# anything resembling production.

BACKUP_DIR="${1:-}"
OVERLAY="${2:-dev}"
NAMESPACE="release-reliability"
DEPLOYMENT="release-reliability"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ -z "${BACKUP_DIR}" || ! -d "${BACKUP_DIR}/k8s/overlays/${OVERLAY}" ]]; then
  echo "usage: $0 <backup-dir> [dev|prod]" >&2
  echo "error: '${BACKUP_DIR}/k8s/overlays/${OVERLAY}' not found" >&2
  exit 1
fi

command -v kubectl >/dev/null 2>&1 || { echo "error: kubectl not found" >&2; exit 1; }

echo "==> Restoring overlay '${OVERLAY}' from ${BACKUP_DIR}"
kubectl apply -k "${BACKUP_DIR}/k8s/overlays/${OVERLAY}"

echo "==> Waiting for rollout"
kubectl -n "${NAMESPACE}" rollout status "deployment/${DEPLOYMENT}" --timeout=180s

echo "==> Running smoke test"
"${SCRIPT_DIR}/smoke-test.sh" "${NAMESPACE}"

echo "Restore complete."
