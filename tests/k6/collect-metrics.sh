#!/bin/bash
# Collect Prometheus metrics after a load test run.
# Usage: bash collect-metrics.sh v1|v2
set -e

VARIANT="${1:-v1}"
PROM="http://localhost:9090"
RESULTS="$(cd "$(dirname "$0")/results" && pwd)"
AWS_REGION="${AWS_REGION:-eu-west-1}"
LAMBDA_PREFIX="${LAMBDA_PREFIX:-hotel-saas-v2}"

query() {
  local OUT=$1; shift
  curl -sf "$PROM/api/v1/query" --data-urlencode "query=$*" > "$RESULTS/${VARIANT}_${OUT}.json"
  echo "  saved ${VARIANT}_${OUT}.json"
}

query_range() {
  local OUT=$1; local START=$2; local END=$3; shift 3
  curl -sf "$PROM/api/v1/query_range" \
    --data-urlencode "query=$*" \
    --data-urlencode "start=$START" \
    --data-urlencode "end=$END" \
    --data-urlencode "step=15s" \
    > "$RESULTS/${VARIANT}_${OUT}_range.json"
  echo "  saved ${VARIANT}_${OUT}_range.json"
}

echo "[metrics] Collecting Prometheus metrics for $VARIANT..."

# ── RQ1 / RQ2 — latency P95 and P99 per tenant ────────────────────────────────
query "per_tenant_p95" \
  "histogram_quantile(0.95, sum by (tenant_id, le) (booking_duration_seconds_bucket))"

query "per_tenant_p99" \
  "histogram_quantile(0.99, sum by (tenant_id, le) (booking_duration_seconds_bucket))"

# ── RQ2 — config resolution latency per tenant ────────────────────────────────
query "config_resolution_p95" \
  "histogram_quantile(0.95, sum by (tenant_id, le) (config_resolution_duration_seconds_bucket))"

query "config_resolution_p99" \
  "histogram_quantile(0.99, sum by (tenant_id, le) (config_resolution_duration_seconds_bucket))"

# ── RQ2 — guest upsert latency per tenant ─────────────────────────────────────
query "guest_upsert_p95" \
  "histogram_quantile(0.95, sum by (tenant_id, le) (guest_upsert_duration_seconds_bucket))"

# ── RQ1 — throughput and error rate per tenant ────────────────────────────────
query "booking_throughput" \
  "sum by (tenant_id) (rate(booking_requests_total[5m]))"

# Total error rate (all non-2xx including expected 4xx — payment declines, availability conflicts)
query "error_rate_total" \
  "sum by (tenant_id) (rate(booking_requests_total{status!~'2..'}[5m])) / sum by (tenant_id) (rate(booking_requests_total[5m]))"

# 5xx only — actual system failures, used as S3 recovery threshold
query "error_rate_5xx" \
  "sum by (tenant_id) (rate(booking_requests_total{status=~'5..'}[5m])) / sum by (tenant_id) (rate(booking_requests_total[5m]))"

query "error_rate_per_tenant" \
  "sum by (tenant_id, status) (rate(booking_requests_total[5m]))"

# ── RQ1 — HPA replica count over time (scalability evidence) ──────────────────
NOW=$(date +%s)
# Derive window from timing.log start if available, otherwise look back 24 h
TIMING_LOG_EARLY="$(dirname "$0")/results/timing.log"
if [ -f "$TIMING_LOG_EARLY" ]; then
  _START_ISO=$(grep "${VARIANT^^} evaluation start" "$TIMING_LOG_EARLY" | tail -1 | awk '{print $NF}')
  if [ -n "$_START_ISO" ]; then
    WINDOW_START=$(date -d "$_START_ISO" +%s 2>/dev/null || date -j -f "%Y-%m-%dT%H:%M:%SZ" "$_START_ISO" +%s 2>/dev/null || echo $((NOW - 86400)))
    WINDOW_START=$((WINDOW_START - 60))
  else
    WINDOW_START=$((NOW - 86400))
  fi
else
  WINDOW_START=$((NOW - 86400))
fi
query_range "hpa_replicas" "$WINDOW_START" "$NOW" \
  "kube_horizontalpodautoscaler_status_current_replicas{horizontalpodautoscaler=~'booking-service-hpa|notification-service-hpa'}"

# ── RQ1 — S3 recovery: 5xx error rate time series (recovery threshold signal) ──
query_range "error_rate_5xx_timeseries" "$WINDOW_START" "$NOW" \
  "sum by (tenant_id) (rate(booking_requests_total{status=~'5..'}[1m])) / sum by (tenant_id) (rate(booking_requests_total[1m]))"

# ── RQ1 — booking latency time series (shows degradation + recovery shape) ─────
query_range "booking_duration_timeseries" "$WINDOW_START" "$NOW" \
  "histogram_quantile(0.95, sum by (tenant_id, le) (rate(booking_duration_seconds_bucket[1m])))"

# ── RQ4 — pipeline wall-clock time from timing.log ────────────────────────────
TIMING_LOG="$(dirname "$0")/results/timing.log"
if [ -f "$TIMING_LOG" ]; then
  START_LINE=$(grep "${VARIANT^^} evaluation start" "$TIMING_LOG" | tail -1 | awk '{print $NF}')
  END_LINE=$(grep "${VARIANT^^} evaluation complete" "$TIMING_LOG" | tail -1 | awk '{print $NF}')
  echo "{\"variant\":\"$VARIANT\",\"start\":\"$START_LINE\",\"end\":\"$END_LINE\"}" \
    > "$RESULTS/${VARIANT}_pipeline_time.json"
  echo "  saved ${VARIANT}_pipeline_time.json (from timing.log)"
else
  echo "  timing.log not found, skipping pipeline time"
fi

# ── RQ2 — Terraform config line count (operational complexity proxy) ───────────
TF_DIR="$(git rev-parse --show-toplevel 2>/dev/null)/infra/terraform/modules/variant-${VARIANT#v}"
if [ -d "$TF_DIR" ]; then
  wc -l "$TF_DIR"/*.tf | tail -1 > "$RESULTS/${VARIANT}_terraform_loc.txt"
  echo "  saved ${VARIANT}_terraform_loc.txt"
fi

# ── S3 async recovery — V1: RabbitMQ queue depth drain log ───────────────────
if [ "$VARIANT" = "v1" ]; then
  QUEUE_LOG="${RESULTS}/v1_queue_depth.log"
  if [ -f "$QUEUE_LOG" ]; then
    FAULT_TS=$(awk -F= '/^# fault_ts=/{print $2}' "$QUEUE_LOG" | tail -1)
    if [ -n "$FAULT_TS" ]; then
      # Derive all recovery metrics from the depth data points, not from script timestamps.
      # restore_ts/recovered_ts in the log reflect when fault-inject.sh restore RAN (after
      # wait $K6_PID), which is long after the pod actually recovered — useless for timing.
      #
      # From the depth samples (lines: "<epoch> <depth>") we compute:
      #   peak_depth       — max queue depth observed
      #   peak_ts          — when peak was reached
      #   pod_recover_ts   — first sample where depth DECREASES (pod started consuming)
      #   drain_ts         — first sample where depth == 0
      #   accumulation_secs  = pod_recover_ts - fault_ts  (how long pod was down)
      #   drain_secs         = drain_ts - pod_recover_ts  (how long to clear backlog)
      #   total_outage_secs  = drain_ts - fault_ts

      eval "$(awk '
        /^#/ { next }
        {
          ts=$1; depth=$2+0
          if (depth > peak) { peak=depth; peak_ts=ts }
          if (prev_depth != "" && depth < prev_depth && pod_recover_ts == "") pod_recover_ts=ts
          if (depth == 0 && drain_ts == "") drain_ts=ts
          prev_depth=depth
        }
        END {
          print "PEAK_DEPTH="peak
          print "PEAK_TS="peak_ts
          print "POD_RECOVER_TS="(pod_recover_ts ? pod_recover_ts : "")
          print "DRAIN_TS="(drain_ts ? drain_ts : "")
        }
      ' "$QUEUE_LOG")"

      if [ -n "$DRAIN_TS" ] && [ -n "$POD_RECOVER_TS" ]; then
        ACCUMULATION_SECS=$((POD_RECOVER_TS - FAULT_TS))
        DRAIN_SECS=$((DRAIN_TS - POD_RECOVER_TS))
        TOTAL_OUTAGE_SECS=$((DRAIN_TS - FAULT_TS))
        printf '{"fault_ts":%s,"peak_depth":%s,"peak_ts":%s,"pod_recover_ts":%s,"drain_ts":%s,"accumulation_secs":%d,"drain_secs":%d,"total_outage_secs":%d}\n' \
          "$FAULT_TS" "$PEAK_DEPTH" "$PEAK_TS" "$POD_RECOVER_TS" "$DRAIN_TS" \
          "$ACCUMULATION_SECS" "$DRAIN_SECS" "$TOTAL_OUTAGE_SECS" \
          > "$RESULTS/${VARIANT}_async_recovery.json"
        echo "  saved ${VARIANT}_async_recovery.json"
        echo "    pod down for ${ACCUMULATION_SECS}s, queue drained in ${DRAIN_SECS}s, total outage ${TOTAL_OUTAGE_SECS}s (peak depth: ${PEAK_DEPTH})"
      else
        echo "  v1_queue_depth.log found but queue never reached 0 — drain incomplete"
      fi
    else
      echo "  v1_queue_depth.log found but fault_ts missing — run fault-inject.sh inject first"
    fi
  else
    echo "  v1_queue_depth.log not found — fault-inject.sh v1 inject/restore not run"
  fi
fi

# ── S3 async recovery — V2: CloudWatch SQS queue depth time series ────────────
# NOTE (methodology limitation): Standard SQS CloudWatch metrics are published
# at 1-minute granularity by AWS. --period 10 is requested for finer bins but
# CloudWatch interpolates between 1-minute samples; it does not provide true
# 10-second resolution. V2 async recovery time is therefore reported with
# 60-second resolution, which may be insufficient to capture sub-minute recovery
# events. This is acknowledged as a measurement precision limitation of the
# prototype evaluation.
if [ "$VARIANT" = "v2" ]; then
  SQS_QUEUE="${LAMBDA_PREFIX}-notification-queue"
  NOW=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  START=$(date -u -d "@$(($(date +%s) - 7200))" +%Y-%m-%dT%H:%M:%SZ)
  echo "[metrics] Querying CloudWatch SQS depth for ${SQS_QUEUE} (last 2h)..."

  aws cloudwatch get-metric-statistics \
    --namespace AWS/SQS \
    --metric-name ApproximateNumberOfMessagesVisible \
    --dimensions "Name=QueueName,Value=${SQS_QUEUE}" \
    --start-time "$START" \
    --end-time "$NOW" \
    --period 10 \
    --statistics Average Maximum \
    --region "${AWS_REGION}" \
    > "$RESULTS/${VARIANT}_sqs_depth.json"
  echo "  saved ${VARIANT}_sqs_depth.json"

  # In-flight messages (received by Lambda but not yet deleted) — shows processing backlog
  aws cloudwatch get-metric-statistics \
    --namespace AWS/SQS \
    --metric-name ApproximateNumberOfMessagesNotVisible \
    --dimensions "Name=QueueName,Value=${SQS_QUEUE}" \
    --start-time "$START" \
    --end-time "$NOW" \
    --period 10 \
    --statistics Average Maximum \
    --region "${AWS_REGION}" \
    > "$RESULTS/${VARIANT}_sqs_inflight.json"
  echo "  saved ${VARIANT}_sqs_inflight.json"

  # Compute recovery time from saved timestamps if available
  RESTORE_TS_FILE="${RESULTS}/v2_restore_ts.txt"
  if [ -f "$RESTORE_TS_FILE" ]; then
    cp "$RESTORE_TS_FILE" "$RESULTS/${VARIANT}_restore_ts.txt" 2>/dev/null || true
    echo "  restore timestamp: $(cat "$RESTORE_TS_FILE") (cross-reference with sqs_depth.json)"
  fi
fi

echo "[metrics] Done. Files written to $RESULTS/"
echo ""
echo "──────────────────────────────────────────────────────"
echo "Next: open Grafana and export the following panels:"
echo "  1. booking.duration P95/P99 per tenant_id  (all 3 scenarios)"
echo "  2. config.resolution.duration P95 per tenant_id  (RQ2 key)"
echo "  3. booking_requests_total error rate time series  (S3 recovery shape)"
echo "  4. HPA current replicas — booking-service + notification-service  (S3 burst)"
echo "  5. booking throughput req/s per tenant  (S1 baseline + S2 burst)"
echo "──────────────────────────────────────────────────────"
