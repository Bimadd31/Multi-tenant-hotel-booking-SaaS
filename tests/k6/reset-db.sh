#!/bin/bash
# Truncates all booking/payment/guest data from all tenant schemas.
# Call before each load test scenario to ensure clean state and avoid
# deterministic date formula (vu*10000+iter) collisions from prior runs.
# Usage: bash tests/k6/reset-db.sh

set -e

NAMESPACE="${NAMESPACE:-hotel}"

echo "[reset-db] Fetching DB connection details from cluster..."

DB_URL=$(kubectl get deployment booking-service -n "$NAMESPACE" \
  -o jsonpath='{.spec.template.spec.containers[0].env[?(@.name=="SPRING_DATASOURCE_URL")].value}')
# jdbc:postgresql://host:5432/dbname  →  extract host
DB_HOST=$(echo "$DB_URL" | sed 's|jdbc:postgresql://||;s|:.*||')
DB_PASS=$(kubectl get deployment booking-service -n "$NAMESPACE" \
  -o jsonpath='{.spec.template.spec.containers[0].env[?(@.name=="SPRING_DATASOURCE_PASSWORD")].value}')

echo "[reset-db] Truncating tenant schemas on $DB_HOST..."

kubectl run "db-reset-$(date +%s)" \
  --rm --restart=Never -i \
  --image=postgres:16 \
  -n "$NAMESPACE" \
  --env="PGPASSWORD=$DB_PASS" \
  --command -- psql -h "$DB_HOST" -U hotel -d hotel_registry -c "
TRUNCATE tenant_a.bookings, tenant_a.payments, tenant_a.guests RESTART IDENTITY CASCADE;
TRUNCATE tenant_b.bookings, tenant_b.payments, tenant_b.guests RESTART IDENTITY CASCADE;
TRUNCATE tenant_c.bookings, tenant_c.payments, tenant_c.guests RESTART IDENTITY CASCADE;
SELECT 'Reset complete' AS status;"

echo "[reset-db] Done."
