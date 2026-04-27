#!/bin/bash
# Run all three V1 load test scenarios in sequence.
# Usage: bash tests/k6/run-v1.sh
set -e

k6_run() {
  local EXIT=0
  k6 run "$@" || EXIT=$?
  if [ $EXIT -ne 0 ] && [ $EXIT -ne 99 ]; then
    echo "[error] k6 failed with exit code $EXIT. Aborting."
    exit $EXIT
  fi
}

versioned_out() {
  local FILE="$1"
  if [ -s "$FILE" ]; then
    echo "${FILE%.json}_$(date +%Y%m%dT%H%M%S).json"
  else
    echo "$FILE"
  fi
}

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
K6_DIR="$REPO_ROOT/tests/k6"
RESULTS="$K6_DIR/results"
mkdir -p "$RESULTS"

# ── RabbitMQ password (needed by fault-inject.sh for queue depth monitoring) ────
export RABBITMQ_PASS="${RABBITMQ_PASS:-$(kubectl exec -n hotel statefulset/rabbitmq \
  -- sh -c 'echo $RABBITMQ_DEFAULT_PASS' 2>/dev/null)}"
if [ -z "$RABBITMQ_PASS" ]; then
  echo "[error] Could not retrieve RABBITMQ_PASS from pod."
  echo "  Check: kubectl exec -n hotel statefulset/rabbitmq -- sh -c 'echo \$RABBITMQ_DEFAULT_PASS'"
  echo "  Or set RABBITMQ_PASS manually before running this script."
  exit 1
fi
echo "[pre-check] RABBITMQ_PASS fetched OK."

# ── Pre-run health check ────────────────────────────────────────────────────────
echo "[pre-check] Verifying pods are healthy..."
kubectl wait --for=condition=ready pod -l app=booking-service   -n hotel --timeout=60s
kubectl wait --for=condition=ready pod -l app=api-gateway       -n hotel --timeout=60s
kubectl wait --for=condition=ready pod -l app=notification-service -n hotel --timeout=60s
echo "[pre-check] All pods ready."

# ── Prometheus reachability check ───────────────────────────────────────────────
echo "[pre-check] Verifying Prometheus is reachable at localhost:9090..."
if ! curl -sf http://localhost:9090/-/healthy > /dev/null; then
  echo "[pre-check] ERROR: Prometheus not reachable. Run:"
  echo "  kubectl port-forward -n monitoring svc/kube-prometheus-stack-prometheus 9090:9090 &"
  exit 1
fi
echo "[pre-check] Prometheus OK."

# ── JWT tokens ─────────────────────────────────────────────────────────────────
export JWT_SECRET="$(kubectl get deployment api-gateway -n hotel \
  -o jsonpath='{.spec.template.spec.containers[0].env[?(@.name=="JWT_SECRET")].value}')"
if [ -z "$JWT_SECRET" ]; then
  echo "[error] JWT_SECRET not found in api-gateway deployment. Aborting."
  exit 1
fi
source "$K6_DIR/generate-tokens.sh"
if [ -z "$TOKEN_TENANT_A" ] || [ -z "$TOKEN_TENANT_B" ] || [ -z "$TOKEN_TENANT_C" ]; then
  echo "[error] Token generation failed. Check generate-tokens.sh. Aborting."
  exit 1
fi
echo "[pre-check] Tokens OK."

# ── API gateway URL ─────────────────────────────────────────────────────────────
export BASE_URL="http://$(kubectl get svc api-gateway -n hotel \
  -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')"
echo "Running against: $BASE_URL"
if [ -z "$BASE_URL" ] || [ "$BASE_URL" = "http://" ]; then
  echo "[error] BASE_URL empty. NLB hostname not assigned. Aborting."
  exit 1
fi

K6_COMMON="--env BASE_URL=$BASE_URL \
  --env TOKEN_TENANT_A=$TOKEN_TENANT_A \
  --env TOKEN_TENANT_B=$TOKEN_TENANT_B \
  --env TOKEN_TENANT_C=$TOKEN_TENANT_C"

echo "V1 evaluation start: $(date +%Y-%m-%dT%H:%M:%S)" >> "$RESULTS/timing.log"

# ── S1 Baseline ────────────────────────────────────────────────────────────────
bash "$K6_DIR/reset-db.sh"
echo "S1 start: $(date +%Y-%m-%dT%H:%M:%S)" >> "$RESULTS/timing.log"
k6_run $K6_COMMON \
  --out json="$(versioned_out "$RESULTS/v1_s1_baseline.json")" \
  "$K6_DIR/s1_baseline.js"
echo "S1 end: $(date +%Y-%m-%dT%H:%M:%S)" >> "$RESULTS/timing.log"
echo "Cooling down 5 min..." && sleep 300

# ── S2 Burst ───────────────────────────────────────────────────────────────────
bash "$K6_DIR/reset-db.sh"
echo "S2 start: $(date +%Y-%m-%dT%H:%M:%S)" >> "$RESULTS/timing.log"
k6_run $K6_COMMON \
  --out json="$(versioned_out "$RESULTS/v1_s2_burst.json")" \
  "$K6_DIR/s2_burst.js"
echo "S2 end: $(date +%Y-%m-%dT%H:%M:%S)" >> "$RESULTS/timing.log"
echo "Cooling down 5 min..." && sleep 300

# ── S3 Resilience — inject fault at T+180s ─────────────────────────────────────
bash "$K6_DIR/reset-db.sh"
echo "S3 start: $(date +%Y-%m-%dT%H:%M:%S)" >> "$RESULTS/timing.log"
( k6_run $K6_COMMON \
  --out json="$(versioned_out "$RESULTS/v1_s3_resilience.json")" \
  "$K6_DIR/s3_resilience.js" ) &
K6_PID=$!
sleep 180
VARIANT=v1 bash "$K6_DIR/fault-inject.sh" inject
echo "Fault injected: $(date +%Y-%m-%dT%H:%M:%S)" >> "$RESULTS/timing.log"
wait $K6_PID
VARIANT=v1 bash "$K6_DIR/fault-inject.sh" restore
echo "Fault restored: $(date +%Y-%m-%dT%H:%M:%S)" >> "$RESULTS/timing.log"
kubectl wait --for=condition=ready pod \
  -l app=notification-service -n hotel --timeout=120s \
  && echo "notification-service recovered: $(date +%Y-%m-%dT%H:%M:%S)" \
  >> "$RESULTS/timing.log"
echo "S3 end: $(date +%Y-%m-%dT%H:%M:%S)" >> "$RESULTS/timing.log"

# Allow Prometheus one more scrape interval before collecting
echo "Waiting 20s for final Prometheus scrape..." && sleep 20

# ── Collect metrics ────────────────────────────────────────────────────────────
bash "$K6_DIR/collect-metrics.sh" v1

echo "V1 evaluation complete: $(date +%Y-%m-%dT%H:%M:%S)" >> "$RESULTS/timing.log"

# ── Derive pipeline wall-clock time from timing.log ───────────────────────────
START_LINE=$(grep "V1 evaluation start" "$RESULTS/timing.log" | tail -1 | awk '{print $NF}')
END_LINE=$(grep "V1 evaluation complete" "$RESULTS/timing.log" | tail -1 | awk '{print $NF}')
echo "{\"variant\":\"v1\",\"start\":\"$START_LINE\",\"end\":\"$END_LINE\"}" \
  > "$RESULTS/v1_pipeline_time.json"

echo "Results written to $RESULTS/"
