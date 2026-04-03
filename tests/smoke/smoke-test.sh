#!/bin/bash
# Smoke test for the booking flow.
# Usage: BASE_URL=http://localhost:8080 bash tests/smoke/smoke-test.sh

set -euo pipefail

BASE_URL="${BASE_URL:-http://localhost:8080}"
JWT_SECRET="${JWT_SECRET:-local-dev-secret-change-in-prod-2026}"
PASS=0
FAIL=0

log() { echo "[smoke] $*"; }
pass() { echo "[PASS] $1"; PASS=$((PASS+1)); }
fail() { echo "[FAIL] $1 - $2"; FAIL=$((FAIL+1)); }

# Token generation helpers.

generate_token() {
  local TENANT_ID="$1"
  if command -v python3 &>/dev/null && python3 -c "import jwt" 2>/dev/null; then
    python3 - <<PYEOF
import jwt, time
payload = {
    "sub": "${TENANT_ID}",
    "tenant_id": "${TENANT_ID}",
    "iat": int(time.time()),
    "exp": 9999999999,
}
token = jwt.encode(payload, "${JWT_SECRET}", algorithm="HS256")
print(token if isinstance(token, str) else token.decode())
PYEOF
  elif command -v jwt &>/dev/null; then
    jwt encode \
      --secret "${JWT_SECRET}" \
      --alg HS256 \
      --sub "${TENANT_ID}" \
      --payload "tenant_id=${TENANT_ID}" \
      --expiry "+7d"
  elif command -v node &>/dev/null; then
    node -e "
      const c = require('crypto');
      const h = s => Buffer.from(s).toString('base64url');
      const p = {sub:'${TENANT_ID}',tenant_id:'${TENANT_ID}',iat:Math.floor(Date.now()/1000),exp:9999999999};
      const hdr = h(JSON.stringify({alg:'HS256',typ:'JWT'}));
      const pay = h(JSON.stringify(p));
      const sig = c.createHmac('sha256','${JWT_SECRET}').update(hdr+'.'+pay).digest('base64url');
      console.log(hdr+'.'+pay+'.'+sig);
    "
  else
    echo "ERROR: need python3+PyJWT, jwt-cli, or node to generate tokens" >&2
    exit 1
  fi
}

# Generate tokens if not already provided in the environment
export TOKEN_TENANT_A="${TOKEN_TENANT_A:-$(generate_token "tenant-a")}"
export TOKEN_TENANT_B="${TOKEN_TENANT_B:-$(generate_token "tenant-b")}"
export TOKEN_TENANT_C="${TOKEN_TENANT_C:-$(generate_token "tenant-c")}"

require_token() {
  local TENANT="$1"
  local VAR="TOKEN_${TENANT^^}"
  VAR="${VAR//-/_}"
  if [ -z "${!VAR:-}" ]; then
    echo "ERROR: $VAR not set" >&2
    exit 1
  fi
  echo "${!VAR}"
}

# Posts a booking request and retries up to 3 times on 402.
post_booking() {
  local TOKEN="$1" ROOM="$2" CHECK_IN="$3" CHECK_OUT="$4"
  local TENANT_NAME="$5" GUEST_EMAIL="$6" GUEST_PHONE="$7"
  local ATTEMPTS=3
  for i in $(seq 1 $ATTEMPTS); do
    local RESP
    RESP=$(curl -s -w "\n%{http_code}" \
      -X POST "${BASE_URL}/bookings" \
      -H "Authorization: Bearer ${TOKEN}" \
      -H "Content-Type: application/json" \
      -d "{
        \"roomId\": \"${ROOM}\",
        \"guestName\": \"${TENANT_NAME}\",
        \"guestEmail\": \"${GUEST_EMAIL}\",
        \"guestPhone\": \"${GUEST_PHONE}\",
        \"checkIn\": \"${CHECK_IN}\",
        \"checkOut\": \"${CHECK_OUT}\"
      }" 2>/dev/null)
    BOOKING_HTTP_CODE=$(echo "$RESP" | tail -1)
    BOOKING_BODY=$(echo "$RESP" | head -1)
    if [ "$BOOKING_HTTP_CODE" != "402" ]; then
      return
    fi
    log "payment declined (attempt $i/$ATTEMPTS), retrying..."
  done
}

# Room UUIDs from seed data.
ROOM_A="a1000001-0000-0000-0000-000000000000"
ROOM_B="b1000001-0000-0000-0000-000000000000"
ROOM_C="c1000001-0000-0000-0000-000000000000"

# Generate run-unique booking dates to avoid conflict with prior runs.
_DAYS_SINCE_2020=$(( ($(date +%s) - 1577836800) / 86400 ))
BOOKING_YEAR=$(( 2200 + _DAYS_SINCE_2020 % 100 ))
_MIN_OF_DAY=$(( ( $(date +%s) % 86400 ) / 60 ))
_BASE_DAY=$(( _MIN_OF_DAY % 23 + 1 ))
CHECK_IN="${BOOKING_YEAR}-06-$(printf '%02d' $_BASE_DAY)"
CHECK_OUT_1="${BOOKING_YEAR}-06-$(printf '%02d' $((_BASE_DAY + 1)))"
CHECK_OUT_2="${BOOKING_YEAR}-06-$(printf '%02d' $((_BASE_DAY + 2)))"
CHECK_OUT_4="${BOOKING_YEAR}-06-$(printf '%02d' $((_BASE_DAY + 4)))"
log "Using dates: ${CHECK_IN} to ${CHECK_OUT_4} (run-unique per minute)"

log "=== 1. Health checks ==="

for SVC_PORT in "tenant-service:8081" "property-service:8082" "payment-service:8083" "booking-service:8084" "api-gateway:8080"; do
  SVC="${SVC_PORT%%:*}"
  PORT="${SVC_PORT##*:}"
  STATUS=$(curl -s -o /dev/null -w "%{http_code}" \
    "http://localhost:${PORT}/actuator/health" 2>/dev/null || echo "000")
  if [ "$STATUS" = "200" ]; then
    pass "$SVC health: UP"
  else
    fail "$SVC health" "HTTP $STATUS"
  fi
done

log "=== 2. Tenant API ==="

TENANTS_RESP=$(curl -s "http://localhost:8081/tenants/tenant-a/config" 2>/dev/null || echo "{}")
if echo "$TENANTS_RESP" | grep -q "loyaltyEnabled\|invoiceFormat\|branded"; then
  pass "tenant-a config reachable"
else
  fail "tenant-a config" "unexpected response, is seed_registry.sql applied? Got: $TENANTS_RESP"
fi

log "=== 3. Booking - tenant-a ==="

TOKEN_A=$(require_token "tenant-a")
post_booking "$TOKEN_A" "$ROOM_A" "$CHECK_IN" "$CHECK_OUT_2" "Smoke Test A" "smoke-a@example.com" "+32400000001"

if [ "$BOOKING_HTTP_CODE" = "201" ]; then
  pass "POST /bookings tenant-a → 201"
  BOOKING_ID_A=$(echo "$BOOKING_BODY" | grep -o '"bookingId":"[^"]*"' | head -1 | cut -d'"' -f4)
  log "  bookingId: $BOOKING_ID_A"
else
  fail "POST /bookings tenant-a" "HTTP $BOOKING_HTTP_CODE - $BOOKING_BODY"
fi

log "=== 4. Booking - tenant-b (branded PDF) ==="

TOKEN_B=$(require_token "tenant-b")
post_booking "$TOKEN_B" "$ROOM_B" "$CHECK_IN" "$CHECK_OUT_1" "Smoke Test B" "smoke-b@example.com" "+32400000002"

if [ "$BOOKING_HTTP_CODE" = "201" ]; then
  pass "POST /bookings tenant-b → 201"
  if echo "$BOOKING_BODY" | grep -q "ref_code"; then
    pass "tenant-b ext_data contains ref_code"
  else
    fail "tenant-b ext_data" "ref_code missing, check BookingService.buildExtData()"
  fi
else
  fail "POST /bookings tenant-b" "HTTP $BOOKING_HTTP_CODE - $BOOKING_BODY"
fi

log "=== 5. Booking - tenant-c (loyalty) ==="

TOKEN_C=$(require_token "tenant-c")
post_booking "$TOKEN_C" "$ROOM_C" "$CHECK_IN" "$CHECK_OUT_4" "Smoke Test C" "smoke-c@example.com" "+32400000003"

if [ "$BOOKING_HTTP_CODE" = "201" ]; then
  pass "POST /bookings tenant-c → 201"
  if echo "$BOOKING_BODY" | grep -q '"guestId"'; then
    pass "tenant-c response contains guestId"
  else
    fail "tenant-c guestId" "guestId missing from booking response"
  fi
  if echo "$BOOKING_BODY" | grep -q "ref_code"; then
    pass "tenant-c booking ext_data contains ref_code (branded_pdf)"
  else
    fail "tenant-c ext_data" "ref_code missing, tenant-c has branded_pdf=true"
  fi
else
  fail "POST /bookings tenant-c" "HTTP $BOOKING_HTTP_CODE - $BOOKING_BODY"
fi

log "=== 6. Auth validation ==="

NO_JWT_CODE=$(curl -s -o /dev/null -w "%{http_code}" \
  -X POST "${BASE_URL}/bookings" \
  -H "Content-Type: application/json" \
  -d '{"roomId":"00000000-0000-0000-0000-000000000000"}' 2>/dev/null)

if [ "$NO_JWT_CODE" = "401" ]; then
  pass "POST /bookings without JWT → 401"
else
  fail "auth rejection" "expected 401, got $NO_JWT_CODE"
fi

log "=== 7. Prometheus metrics ==="

METRICS=$(curl -s "http://localhost:8084/actuator/prometheus" 2>/dev/null || echo "")
if echo "$METRICS" | grep -q "booking_requests_total"; then
  pass "booking_requests_total metric present"
else
  fail "prometheus metrics" "booking_requests_total not found"
fi

if echo "$METRICS" | grep -q "booking_duration_seconds"; then
  pass "booking_duration_seconds metric present"
else
  fail "prometheus metrics" "booking_duration_seconds not found"
fi

log "=== 8. Payment service ==="

PAYMENT_RESP=$(curl -s -w "\n%{http_code}" \
  -X POST "http://localhost:8083/payments/simulate" \
  -H "X-Tenant-ID: tenant-a" \
  -H "Content-Type: application/json" \
  -d '{
    "bookingId": "00000000-0000-0000-0000-000000000001",
    "tenantId": "tenant-a",
    "amount": 100.00,
    "currency": "EUR"
  }' 2>/dev/null)

PAYMENT_CODE=$(echo "$PAYMENT_RESP" | tail -1)
PAYMENT_BODY=$(echo "$PAYMENT_RESP" | head -1)

if [ "$PAYMENT_CODE" = "200" ]; then
  pass "POST /payments/simulate → 200"
  if echo "$PAYMENT_BODY" | grep -qE '"status":"(settled|declined)"'; then
    pass "payment status is settled or declined"
  else
    fail "payment response" "status field missing"
  fi
else
  fail "POST /payments/simulate" "HTTP $PAYMENT_CODE - $PAYMENT_BODY"
fi

echo ""
echo "======================================"
echo "Smoke test results: ${PASS} passed, ${FAIL} failed"
echo "======================================"

[ "$FAIL" -eq 0 ] && exit 0 || exit 1
