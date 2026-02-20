CREATE TABLE rooms (
    id              UUID          PRIMARY KEY DEFAULT gen_random_uuid(),
    property_id     UUID          NOT NULL,
    room_number     VARCHAR(16),
    room_type       VARCHAR(64),
    price_per_night NUMERIC(10,2),
    is_available    BOOLEAN       DEFAULT true
);
