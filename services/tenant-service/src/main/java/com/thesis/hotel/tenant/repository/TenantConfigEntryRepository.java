package com.thesis.hotel.tenant.repository;

import com.thesis.hotel.tenant.entity.TenantConfigEntry;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface TenantConfigEntryRepository
        extends JpaRepository<TenantConfigEntry, TenantConfigEntry.Key> {

    List<TenantConfigEntry> findByTenantId(String tenantId);
}
