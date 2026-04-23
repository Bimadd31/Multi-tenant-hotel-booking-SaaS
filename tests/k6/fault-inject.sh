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
AWS_REGION="${AWS_REGION:-eu-west-1}"
LAMBDA_PREFIX="${LAMBDA_PREFIX:-hotel-saas-v2}"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
RESULTS_DIR="${SCRIPT_DIR}/results"
mkdir -p "$RESULTS_DIR"

# ── RabbitMQ queue depth helper ────────────────────────────────────────────────
# Queries the notification-queue message count via rabbitmqctl inside the pod.
# Returns the numeric depth, or "err" on failure.

_rabbitmq_depth() {
  local pod
  pod=$(kubectl get pod -n "${NAMESPACE}" -l app=rabbitmq \
        -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
  [ -z "$pod" ] && { echo "err"; return; }
  kubectl exec -n "${NAMESPACE}" "$pod" -- \
    rabbitmqctl list_queues name messages 2>/dev/null \
    | awk '$1=="notification-queue" {print $2; exit}' || echo "err"
}

case "${VARIANT}-${ACTION}" in

  v1-inject)
    LOG="${RESULTS_DIR}/v1_queue_depth.log"
    PID_FILE="${RESULTS_DIR}/v1_queue_monitor.pid"
    FAULT_TS=$(date +%s)

    echo "[fault-inject] V1: deleting notification-service pod in namespace ${NAMESPACE}..."
    kubectl delete pod -l app=notification-service -n "${NAMESPACE}" --grace-period=0 --force
    echo "[fault-inject] Pod deleted. Deployment controller will restart it."

    echo "# fault_ts=${FAULT_TS}" > "$LOG"
    echo "[fault-inject] Starting queue depth monitor → ${LOG}"

    # Background loop: samples queue depth every 5 s until the queue drains.
    # Stops automatically once depth reaches 0; v1-restore kills it otherwise.
    (
      set +e
      while true; do
        DEPTH=$(_rabbitmq_depth)
        echo "$(date +%s) ${DEPTH}" >> "$LOG"
        [ "${DEPTH}" = "0" ] && break
        sleep 5
      done
    ) &
    echo $! > "$PID_FILE"
    echo "[fault-inject] Monitor PID $! running."
    ;;

  v1-restore)
    LOG="${RESULTS_DIR}/v1_queue_depth.log"
    PID_FILE="${RESULTS_DIR}/v1_queue_monitor.pid"

    echo "[fault-inject] V1: notification-service pod is auto-restored by Deployment controller."

    # Stop background monitor from inject phase
    if [ -f "$PID_FILE" ]; then
      MONITOR_PID=$(cat "$PID_FILE")
      kill "$MONITOR_PID" 2>/dev/null || true
      rm -f "$PID_FILE"
      echo "[fault-inject] Stopped background monitor (PID ${MONITOR_PID})."
    fi

    # Wait for pod to become ready before measuring drain
    echo "[fault-inject] Waiting for notification-service rollout..."
    kubectl rollout status deployment/notification-service -n "${NAMESPACE}" --timeout=120s

    RESTORE_TS=$(date +%s)
    echo "# restore_ts=${RESTORE_TS}" >> "$LOG"
    echo "[fault-inject] Pod ready at $(date -u +%H:%M:%SZ). Polling queue until drained..."

    while true; do
      DEPTH=$(_rabbitmq_depth) || DEPTH="err"
      TS=$(date +%s)
      printf "%d %s\n" "$TS" "$DEPTH" | tee -a "$LOG"
      [ "${DEPTH}" = "0" ] && break
      sleep 5
    done

    RECOVERED_TS=$(date +%s)
    echo "# recovered_ts=${RECOVERED_TS}" >> "$LOG"
    RECOVERY_SECS=$((RECOVERED_TS - RESTORE_TS))
    echo "[fault-inject] Queue drained. Recovery time: ${RECOVERY_SECS}s after pod ready."
    kubectl get pods -n "${NAMESPACE}" -l app=notification-service
    ;;

  v2-inject)
    echo "[fault-inject] V2: setting notification Lambda reserved concurrency to 0..."
    aws lambda put-function-concurrency \
      --function-name "${LAMBDA_PREFIX}-notification" \
      --reserved-concurrent-executions 0 \
      --region "${AWS_REGION}"
    echo "  ${LAMBDA_PREFIX}-notification: concurrency=0"
    date +%s > "${RESULTS_DIR}/v2_fault_ts.txt"
    echo "[fault-inject] Fault timestamp saved to results/v2_fault_ts.txt"
    ;;

  v2-restore)
    echo "[fault-inject] V2: removing notification Lambda reserved concurrency..."
    aws lambda delete-function-concurrency \
      --function-name "${LAMBDA_PREFIX}-notification" \
      --region "${AWS_REGION}"
    echo "  ${LAMBDA_PREFIX}-notification: concurrency restored"
    date +%s > "${RESULTS_DIR}/v2_restore_ts.txt"
    echo "[fault-inject] Restore timestamp saved. Run collect-metrics.sh v2 post-test for SQS drain data."
    ;;

  *)
    echo "Usage: VARIANT=v1|v2 $0 inject|restore" >&2
    exit 1
    ;;
esac
