#!/bin/sh
# Initialises per-tenant PostgreSQL schemas for local dev.
# Run by the db-seed service in docker-compose after postgres is healthy.
# Safe to re-run if data already exists.

set -e

HOST="${POSTGRES_HOST:-postgres}"
USER="${POSTGRES_USER:-hotel}"
DB="${POSTGRES_DB:-hotel_registry}"
export PGPASSWORD="${POSTGRES_PASSWORD:-hotel}"

PSQL="psql -h $HOST -U $USER -d $DB -v ON_ERROR_STOP=1"

# 1) Seed registry.
echo "[seed] Seeding registry..."
$PSQL -f /db/seeds/seed_registry.sql
echo "[seed] Registry ready."

# 2) Run per-tenant migrations.
for SCHEMA in tenant_a tenant_b tenant_c; do
    echo "[seed] Checking schema: $SCHEMA"

    $PSQL -c "CREATE SCHEMA IF NOT EXISTS \"$SCHEMA\";"

    # Skip if rooms table already exists.
    ROOMS_EXISTS=$($PSQL -tAc \
        "SELECT COUNT(*) FROM information_schema.tables \
         WHERE table_schema='$SCHEMA' AND table_name='rooms';")
    ROOMS_EXISTS=$(echo "$ROOMS_EXISTS" | tr -d '[:space:]')

    if [ "$ROOMS_EXISTS" = "1" ]; then
        echo "[seed] Schema $SCHEMA already migrated, skipping."
        continue
    fi

    echo "[seed] Running migrations for $SCHEMA..."
    PGOPTIONS="-c search_path=$SCHEMA" $PSQL \
        -f /db/migration/tenant/V001__create_rooms.sql \
        -f /db/migration/tenant/V002__create_bookings.sql \
        -f /db/migration/tenant/V003__create_payments.sql \
        -f /db/migration/tenant/V004__create_guests.sql \
        -f /db/migration/tenant/V005__drop_redundant_tenant_id.sql
    echo "[seed] Schema $SCHEMA migrated."
done

# V005 idempotent catch-up: drop tenant_id if it still exists (previously seeded schemas)
for SCHEMA in tenant_a tenant_b tenant_c; do
    HAS_COL=$($PSQL -tAc \
        "SELECT COUNT(*) FROM information_schema.columns \
         WHERE table_schema='$SCHEMA' AND table_name='payments' AND column_name='tenant_id';")
    HAS_COL=$(echo "$HAS_COL" | tr -d '[:space:]')
    if [ "$HAS_COL" = "1" ]; then
        echo "[seed] Applying V005 to $SCHEMA (catch-up)..."
        PGOPTIONS="-c search_path=$SCHEMA" $PSQL \
            -f /db/migration/tenant/V005__drop_redundant_tenant_id.sql
    fi
done

# 3) Seed rooms.
# Check tenant_a first; all tenants are seeded together.
ROOM_COUNT=$($PSQL -tAc "SELECT COUNT(*) FROM tenant_a.rooms;")
ROOM_COUNT=$(echo "$ROOM_COUNT" | tr -d '[:space:]')

if [ "$ROOM_COUNT" -gt "0" ]; then
    echo "[seed] Rooms already seeded ($ROOM_COUNT rows in tenant_a), skipping."
else
    echo "[seed] Seeding rooms..."
    $PSQL -f /db/seeds/seed_rooms.sql
    echo "[seed] Rooms seeded."
fi

echo "[seed] Initialisation complete."
