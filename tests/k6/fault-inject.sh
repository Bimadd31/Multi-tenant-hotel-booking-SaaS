#!/bin/bash
# Fault injection helper for s3_resilience.js.
# Usage:
#   VARIANT=v1 ./fault-inject.sh inject
#   VARIANT=v1 ./fault-inject.sh restore
#   VARIANT=v2 ./fault-inject.sh inject
#   VARIANT=v2 ./fault-inject.sh restore

set -e

VARIANT="${VARIANT:-v1}"
ACTION="${1:-inject}"
NAMESPACE="${NAMESPACE:-hotel}"
AWS_REGION="${AWS_REGION:-eu-north-1}"
LAMBDA_PREFIX="${LAMBDA_PREFIX:-hotel-saas-v2}"

case "${VARIANT}-${ACTION}" in

  v1-inject)
    echo "[fault-inject] V1: deleting booking-service pods in namespace ${NAMESPACE}..."
    kubectl delete pod -l app=booking-service -n "${NAMESPACE}" --grace-period=0 --force
    echo "[fault-inject] Pods deleted. Deployment controller will restart them."
    ;;

  v1-restore)
    echo "[fault-inject] V1: pod is auto-restored by Deployment controller."
    kubectl get pods -n "${NAMESPACE}" -l app=booking-service
    ;;

  v2-inject)
    echo "[fault-inject] V2: setting Lambda reserved concurrency to 0 (no invocations)..."
    for FN in notification invoice hook; do
      aws lambda put-function-concurrency \
        --function-name "${LAMBDA_PREFIX}-${FN}" \
        --reserved-concurrent-executions 0 \
        --region "${AWS_REGION}"
      echo "  ${LAMBDA_PREFIX}-${FN}: concurrency=0"
    done
    ;;

  v2-restore)
    echo "[fault-inject] V2: removing reserved concurrency (restoring Lambda scaling)..."
    for FN in notification invoice hook; do
      aws lambda delete-function-concurrency \
        --function-name "${LAMBDA_PREFIX}-${FN}" \
        --region "${AWS_REGION}"
      echo "  ${LAMBDA_PREFIX}-${FN}: concurrency restored"
    done
    ;;

  *)
    echo "Usage: VARIANT=v1|v2 $0 inject|restore" >&2
    exit 1
    ;;
esac
