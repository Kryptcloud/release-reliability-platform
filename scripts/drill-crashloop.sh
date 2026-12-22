#!/usr/bin/env bash
set -euo pipefail
# Incident drill: force CrashLoopBackOff, practise the diagnosis,
# then roll back.
#
# Usage:
#   scripts/drill-crashloop.sh [namespace]
#
# Patches the container command to exit immediately. The pod will
# crash-loop; the Deployment keeps the old ReplicaSet serving only if
# this is a new revision (it is - patching the pod template creates
# one) and maxUnavailable=0 holds. Diagnose with the runbook:
# docs/runbooks/crashloopbackoff.md

NAMESPACE="${1:-release-reliability}"
DEPLOYMENT="release-reliability"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

command -v kubectl >/dev/null 2>&1 || { echo "error: kubectl not found" >&2; exit 1; }

if [[ "${ASSUME_YES:-}" != "1" ]]; then
  read -r -p "This will crash-loop the app in namespace '${NAMESPACE}'. Continue? [y/N] " reply
  case "${reply}" in
    y|Y|yes|YES) ;;
    *) echo "Aborted."; exit 0 ;;
  esac
fi

echo "==> Patching container command to exit 1 immediately"
kubectl -n "${NAMESPACE}" patch "deployment/${DEPLOYMENT}" --type=strategic -p \
  '{"spec":{"template":{"spec":{"containers":[{"name":"app","command":["/bin/sh","-c","echo drill: intentional crash; exit 1"]}]}}}}'

echo "==> Waiting 60s for CrashLoopBackOff to develop"
sleep 60
kubectl -n "${NAMESPACE}" get pods

echo "==> Diagnosis commands from the runbook:"
echo "    kubectl -n ${NAMESPACE} describe pod <pod>"
echo "    kubectl -n ${NAMESPACE} logs <pod> --previous"
kubectl -n "${NAMESPACE}" get pods -o name | head -n 1 | while read -r pod; do
  echo "--- last events for ${pod} ---"
  kubectl -n "${NAMESPACE}" describe "${pod}" | tail -n 20 || true
done

echo "==> Rolling back"
"${SCRIPT_DIR}/rollback.sh" "${NAMESPACE}" "${DEPLOYMENT}"

echo "Drill complete. In a real incident the fix is the same shape:"
echo "read the previous logs, fix the cause, or roll back first."
