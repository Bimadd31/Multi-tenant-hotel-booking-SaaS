package com.thesis.hotel.tenant.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.IdClass;
import jakarta.persistence.Table;

import java.io.Serializable;
import java.time.Instant;

@Entity
@Table(name = "tenant_config", schema = "tenant_registry")
@IdClass(TenantConfigEntry.Key.class)
public class TenantConfigEntry {

    @Id
    @Column(name = "tenant_id")
    private String tenantId;

    @Id
    @Column(name = "config_key")
    private String configKey;

    @Column(name = "config_value")
    private String configValue;

    @Column(name = "updated_at")
    private Instant updatedAt;

    public String  getTenantId()   { return tenantId; }
    public String  getConfigKey()  { return configKey; }
    public String  getConfigValue(){ return configValue; }
    public Instant getUpdatedAt()  { return updatedAt; }

    public record Key(String tenantId, String configKey) implements Serializable {}
}
