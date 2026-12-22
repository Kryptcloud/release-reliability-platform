#!/usr/bin/env bash
set -euo pipefail
# Snapshot the desired state (git manifests) + live cluster state.
#
# Usage:
#   scripts/backup-config.sh [namespace] [backup-root]
#
# The manifests in k8s/ are the source of truth, so a backup is mostly
# a timestamped copy of them, plus a dump of what the cluster actually
# has (for diffing during an incident). Secrets are deliberately NOT
# exported - back those up through your secrets manager, not a folder.

NAMESPACE="${1:-release-reliability}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
BACKUP_ROOT="${2:-${REPO_ROOT}/backups}"
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
DEST="${BACKUP_ROOT}/${TIMESTAMP}"

command -v kubectl >/dev/null 2>&1 || { echo "error: kubectl not found" >&2; exit 1; }

mkdir -p "${DEST}"

echo "==> Copying desired-state manifests"
cp -R "${REPO_ROOT}/k8s" "${DEST}/k8s"
cp -R "${REPO_ROOT}/monitoring" "${DEST}/monitoring"

echo "==> Dumping live cluster state from namespace ${NAMESPACE}"
kubectl -n "${NAMESPACE}" get \
  deployment,service,ingress,hpa,pdb,networkpolicy,configmap,serviceaccount \
  -o yaml > "${DEST}/cluster-state.yaml"

cat > "${DEST}/README.txt" <<EOF
Backup taken: ${TIMESTAMP}
Namespace:    ${NAMESPACE}

k8s/ + monitoring/  desired state (source of truth, restore from these)
cluster-state.yaml  live state at backup time (reference/diff only -
                    it contains cluster-assigned fields, do not apply
                    it directly)

Restore with: scripts/restore-config.sh ${DEST} [dev|prod]
EOF

echo "Backup written to ${DEST}"
