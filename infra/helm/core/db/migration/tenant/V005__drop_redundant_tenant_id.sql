-- tenant_id is redundant under schema-per-tenant isolation: the schema boundary
-- already enforces the tenant scope, as documented on the guests table (V004).
ALTER TABLE bookings DROP COLUMN tenant_id;
ALTER TABLE payments DROP COLUMN tenant_id;

DROP INDEX IF EXISTS idx_bookings_tenant;
DROP INDEX IF EXISTS idx_payments_tenant;
