ALTER TABLE tenant_config
    ADD COLUMN updated_at TIMESTAMPTZ DEFAULT now();
