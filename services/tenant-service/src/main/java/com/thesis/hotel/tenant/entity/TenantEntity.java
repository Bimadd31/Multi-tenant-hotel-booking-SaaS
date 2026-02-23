package com.thesis.hotel.tenant.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;

@Entity
@Table(name = "tenants", schema = "tenant_registry")
public class TenantEntity {

    @Id
    private String id;

    private String name;

    @Column(name = "schema_name")
    private String schemaName;

    @Column(name = "plan_tier")
    private String planTier;

    @Column(name = "created_at")
    private Instant createdAt;

    public String getId()         { return id; }
    public String getName()       { return name; }
    public String getSchemaName() { return schemaName; }
    public String getPlanTier()   { return planTier; }
    public Instant getCreatedAt() { return createdAt; }
}
