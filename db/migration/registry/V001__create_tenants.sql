CREATE TABLE tenants (
    id          VARCHAR(64)  PRIMARY KEY,
    name        VARCHAR(255) NOT NULL,
    schema_name VARCHAR(64)  NOT NULL UNIQUE,
    plan_tier   VARCHAR(32)  NOT NULL,
    created_at  TIMESTAMPTZ  DEFAULT now()
);
