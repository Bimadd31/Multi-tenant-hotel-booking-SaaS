-- guests is its own entity — schema isolation handles the tenant boundary.
-- last_booking_id is a bare UUID (no FK) to avoid circular reference with bookings.guest_id.
CREATE TABLE guests (
    id              UUID          PRIMARY KEY DEFAULT gen_random_uuid(),
    guest_email     VARCHAR(255)  NOT NULL UNIQUE,
    guest_name      VARCHAR(255),
    guest_phone     VARCHAR(32),
    total_bookings  INTEGER       DEFAULT 0,
    last_booking_id UUID,
    created_at      TIMESTAMPTZ   DEFAULT now(),
    updated_at      TIMESTAMPTZ   DEFAULT now(),
    ext_data        JSONB
);

CREATE INDEX idx_guests_email    ON guests(guest_email);
CREATE INDEX idx_guests_ext_data ON guests USING GIN (ext_data);

-- Move guest identity out of bookings; replace redundant columns with FK.
ALTER TABLE bookings
    DROP COLUMN guest_name,
    DROP COLUMN guest_email,
    DROP COLUMN guest_phone,
    ADD  COLUMN guest_id UUID REFERENCES guests(id);

CREATE INDEX idx_bookings_guest ON bookings(guest_id);
