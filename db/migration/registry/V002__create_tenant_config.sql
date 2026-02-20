CREATE TABLE tenant_config (
    tenant_id    VARCHAR(64)  NOT NULL REFERENCES tenants(id),
    config_key   VARCHAR(128) NOT NULL,
    config_value TEXT         NOT NULL,
    PRIMARY KEY (tenant_id, config_key)
);
