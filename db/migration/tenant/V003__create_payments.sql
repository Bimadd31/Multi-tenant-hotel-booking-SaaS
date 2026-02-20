CREATE TABLE payments (
    id             UUID          PRIMARY KEY DEFAULT gen_random_uuid(),
    booking_id     UUID          NOT NULL,
    tenant_id      VARCHAR(64)   NOT NULL,
    amount         NUMERIC(10,2) NOT NULL,
    currency       VARCHAR(3)    DEFAULT 'EUR',
    status         VARCHAR(32)   NOT NULL,
    transaction_id UUID,
    processed_at   TIMESTAMPTZ   DEFAULT now()
);

CREATE INDEX idx_payments_booking ON payments(booking_id);
CREATE INDEX idx_payments_tenant  ON payments(tenant_id);
