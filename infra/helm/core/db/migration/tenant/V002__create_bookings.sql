CREATE TABLE bookings (
    id          UUID          PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id   VARCHAR(64)   NOT NULL,
    guest_name  VARCHAR(255),
    guest_email VARCHAR(255),
    guest_phone VARCHAR(32),
    room_id     UUID          REFERENCES rooms(id),
    check_in    DATE,
    check_out   DATE,
    total_price NUMERIC(10,2),
    status      VARCHAR(32)   DEFAULT 'confirmed',
    ext_data    JSONB,
    created_at  TIMESTAMPTZ   DEFAULT now()
);

CREATE INDEX idx_bookings_tenant   ON bookings(tenant_id);
CREATE INDEX idx_bookings_ext_data ON bookings USING GIN (ext_data);
