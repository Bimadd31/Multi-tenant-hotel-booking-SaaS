-- Tenant registry seed
-- Run against the tenant_registry schema

SET search_path TO tenant_registry;

INSERT INTO tenants (id, name, schema_name, plan_tier, created_at) VALUES
    ('tenant-a', 'Hotel Alpha',   'tenant_a', 'basic',      now()),
    ('tenant-b', 'Hotel Bravo',   'tenant_b', 'standard',   now()),
    ('tenant-c', 'Hotel Charlie', 'tenant_c', 'enterprise', now())
ON CONFLICT (id) DO NOTHING;

-- tenant-a: basic tier, email only, no extensions
INSERT INTO tenant_config (tenant_id, config_key, config_value, updated_at) VALUES
    ('tenant-a', 'invoice_format',    'default',   now()),
    ('tenant-a', 'notifications',     'email',     now()),
    ('tenant-a', 'loyalty_enabled',   'false',     now())
ON CONFLICT (tenant_id, config_key) DO UPDATE
    SET config_value = EXCLUDED.config_value,
        updated_at   = EXCLUDED.updated_at;

-- tenant-b: standard tier, branded PDF + email+sms, no loyalty
INSERT INTO tenant_config (tenant_id, config_key, config_value, updated_at) VALUES
    ('tenant-b', 'invoice_format',    'branded_pdf', now()),
    ('tenant-b', 'notifications',     'email+sms',   now()),
    ('tenant-b', 'loyalty_enabled',   'false',       now())
ON CONFLICT (tenant_id, config_key) DO UPDATE
    SET config_value = EXCLUDED.config_value,
        updated_at   = EXCLUDED.updated_at;

-- tenant-c: enterprise tier, branded PDF + email+sms + loyalty
INSERT INTO tenant_config (tenant_id, config_key, config_value, updated_at) VALUES
    ('tenant-c', 'invoice_format',    'branded_pdf', now()),
    ('tenant-c', 'notifications',     'email+sms',   now()),
    ('tenant-c', 'loyalty_enabled',   'true',        now())
ON CONFLICT (tenant_id, config_key) DO UPDATE
    SET config_value = EXCLUDED.config_value,
        updated_at   = EXCLUDED.updated_at;
