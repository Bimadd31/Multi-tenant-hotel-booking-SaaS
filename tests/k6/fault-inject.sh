#!/bin/bash
# Fault injection helper for s3_resilience.js.
# Usage:
#   VARIANT=v1 ./fault-inject.sh inject
#   VARIANT=v1 ./fault-inject.sh restore
#   VARIANT=v2 ./fault-inject.sh inject
#   VARIANT=v2 ./fault-inject.sh restore
#
# V1 queue depth polling requires:
#   - kubectl access to the cluster (same as the rest of this script)
#   - jq installed locally
#   - RABBITMQ_USER / RABBITMQ_PASS env vars (defaults: hotel / "")
#     Set RABBITMQ_PASS to the value from your Terraform tfvars before running S3.

set -e

VARIANT="${VARIANT:-v1}"
ACTION="${1:-inject}"
NAMESPACE="${NAMESPACE:-hotel}"
AWS_REGION="${AWS_REGION:-eu-west-1}"
LAMBDA_PREFIX="${LAMBDA_PREFIX:-hotel-saas-v2}"
RABBITMQ_USER="${RABBITMQ_USER:-hotel}"
RABBITMQ_PASS="${RABBITMQ_PASS:-}"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
RESULTS_DIR="${SCRIPT_DIR}/results"
mkdir -p "$RESULTS_DIR"

# ── Port-forward helpers ───────────────────────────────────────────────────────
# Opens kubectl port-forward to rabbitmq:15672 once; _rabbitmq_depth then uses
# a local curl — no kubectl exec overhead on every poll sample.

_pf_start() {
  local pf_pid_file="${RESULTS_DIR}/v1_rabbitmq_pf.pid"
  _pf_stop   # kill any leftover from a previous run
  kubectl port-forward svc/rabbitmq -n "${NAMESPACE}" 15672:15672 >/dev/null 2>&1 &
  echo $! > "$pf_pid_file"
  # Wait up to 8 s for the management API to respond
  local i
  for i in 1 2 3 4 5 6 7 8; do
    curl -sf -u "${RABBITMQ_USER}:${RABBITMQ_PASS}" \
      "http://localhost:15672/api/overview" >/dev/null 2>&1 && return 0
    sleep 1
  done
  echo "[fault-inject] Warning: RabbitMQ management API not responding after 8s." >&2
}

_pf_stop() {
  local pf_pid_file="${RESULTS_DIR}/v1_rabbitmq_pf.pid"
  if [ -f "$pf_pid_file" ]; then
    kill "$(cat "$pf_pid_file")" 2>/dev/null || true
    rm -f "$pf_pid_file"
  fi
  # Kill any stray port-forward not tracked by PID file (e.g. from a previous crash)
  pkill -f "kubectl port-forward svc/rabbitmq" 2>/dev/null || true
  sleep 1
}

# ── Queue depth query ──────────────────────────────────────────────────────────
# Direct HTTP call to the management API via the local port-forward.
# Returns the numeric depth, or "err" on any failure.

_rabbitmq_depth() {
  local depth
  depth=$(curl -sf -u "${RABBITMQ_USER}:${RABBITMQ_PASS}" \
    "http://localhost:15672/api/queues/%2F/notification-queue" \
    | jq -r 'if type == "object" then (.messages // 0 | tostring) else "err" end' \
    2>/dev/null) || depth="err"
  # jq exits 0 on empty stdin (curl auth failure) producing empty output — treat as err
  echo "${depth:-err}"
}

case "${VARIANT}-${ACTION}" in

  v1-inject)
    LOG="${RESULTS_DIR}/v1_queue_depth.log"
    PID_FILE="${RESULTS_DIR}/v1_queue_monitor.pid"
    FAULT_TS=$(date +%s)

    echo "[fault-inject] V1: deleting notification-service pod in namespace ${NAMESPACE}..."
    kubectl delete pod -l app=notification-service -n "${NAMESPACE}" --grace-period=0 --force
    echo "[fault-inject] Pod deleted. Deployment controller will restart it."

    echo "[fault-inject] Opening RabbitMQ management port-forward..."
    _pf_start

    echo "# fault_ts=${FAULT_TS}" > "$LOG"
    echo "[fault-inject] Starting queue depth monitor → ${LOG}"

    # Background loop: samples queue depth every 5 s via the management HTTP API.
    # Stops automatically once depth reaches 0; v1-restore kills it otherwise.
    (
      set +e
      ERR_COUNT=0
      while true; do
        DEPTH=$(_rabbitmq_depth)
        echo "$(date +%s) ${DEPTH}" >> "$LOG"
        [ "${DEPTH}" = "0" ] && break
        if [ "${DEPTH}" = "err" ]; then
          ERR_COUNT=$((ERR_COUNT + 1))
          [ "$ERR_COUNT" -ge 10 ] && echo "[fault-inject] Monitor: API unreachable for 50s, stopping." >> "$LOG" && break
        else
          ERR_COUNT=0
        fi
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

    # Ensure port-forward is still alive (may have died if inject was long ago)
    if ! curl -sf -u "${RABBITMQ_USER}:${RABBITMQ_PASS}" \
        "http://localhost:15672/api/overview" >/dev/null 2>&1; then
      echo "[fault-inject] Port-forward not active; restarting..."
      _pf_start
    fi

    # Wait for pod to become ready before measuring drain
    echo "[fault-inject] Waiting for notification-service rollout..."
    kubectl rollout status deployment/notification-service -n "${NAMESPACE}" --timeout=120s

    RESTORE_TS=$(date +%s)
    echo "# restore_ts=${RESTORE_TS}" >> "$LOG"

    if curl -sf -u "${RABBITMQ_USER}:${RABBITMQ_PASS}" \
        "http://localhost:15672/api/overview" >/dev/null 2>&1; then
      echo "[fault-inject] Pod ready at $(date -u +%H:%M:%SZ). Polling queue until drained..."
      ERR_COUNT=0
      while true; do
        DEPTH=$(_rabbitmq_depth) || DEPTH="err"
        TS=$(date +%s)
        printf "%d %s\n" "$TS" "$DEPTH" | tee -a "$LOG"
        [ "${DEPTH}" = "0" ] && break
        if [ "${DEPTH}" = "err" ]; then
          ERR_COUNT=$((ERR_COUNT + 1))
          [ "$ERR_COUNT" -ge 5 ] && echo "[fault-inject] Management API unreachable; skipping drain poll." && break
        else
          ERR_COUNT=0
        fi
        sleep 5
      done
    else
      echo "[fault-inject] Management API not reachable (set RABBITMQ_PASS). Skipping drain poll." >&2
      echo "# drain_poll=skipped" >> "$LOG"
    fi

    RECOVERED_TS=$(date +%s)
    echo "# recovered_ts=${RECOVERED_TS}" >> "$LOG"
    RECOVERY_SECS=$((RECOVERED_TS - RESTORE_TS))
    echo "[fault-inject] Recovery time: ${RECOVERY_SECS}s after pod ready."
    kubectl get pods -n "${NAMESPACE}" -l app=notification-service

    _pf_stop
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
