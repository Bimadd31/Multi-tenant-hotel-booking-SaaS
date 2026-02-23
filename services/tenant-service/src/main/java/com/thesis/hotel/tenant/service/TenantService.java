package com.thesis.hotel.tenant.service;

import com.thesis.hotel.domain.TenantConfig;
import com.thesis.hotel.tenant.entity.TenantConfigEntry;
import com.thesis.hotel.tenant.entity.TenantEntity;
import com.thesis.hotel.tenant.repository.TenantConfigEntryRepository;
import com.thesis.hotel.tenant.repository.TenantRepository;
import org.springframework.cache.annotation.Cacheable;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

@Service
@Transactional(readOnly = true)
public class TenantService {

    private final TenantRepository tenantRepo;
    private final TenantConfigEntryRepository configRepo;

    public TenantService(TenantRepository tenantRepo,
                         TenantConfigEntryRepository configRepo) {
        this.tenantRepo = tenantRepo;
        this.configRepo = configRepo;
    }

    /**
     * Resolves tenant config flags and returns TenantConfig.
     * Result is cached for 30 seconds.
     */
    @Cacheable(value = "tenantConfig", key = "#tenantId")
    public TenantConfig getConfig(String tenantId) {
        requireTenantExists(tenantId);

        List<TenantConfigEntry> entries = configRepo.findByTenantId(tenantId);
        Map<String, String> cfg = entries.stream()
            .collect(Collectors.toMap(TenantConfigEntry::getConfigKey,
                                      TenantConfigEntry::getConfigValue));

        return new TenantConfig(
            tenantId,
            cfg.getOrDefault("invoice_format", "default"),
            cfg.getOrDefault("notifications", "email"),
            Boolean.parseBoolean(cfg.getOrDefault("loyalty_enabled", "false"))
        );
    }

    /**
     * Returns the PostgreSQL schema name for a tenant.
     */
    public String getSchemaName(String tenantId) {
        return requireTenantExists(tenantId).getSchemaName();
    }

    private TenantEntity requireTenantExists(String tenantId) {
        return tenantRepo.findById(tenantId)
            .orElseThrow(() -> new ResponseStatusException(
                HttpStatus.NOT_FOUND, "Tenant not found: " + tenantId));
    }
}
