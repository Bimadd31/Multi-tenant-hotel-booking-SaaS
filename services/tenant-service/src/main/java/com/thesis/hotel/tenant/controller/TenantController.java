package com.thesis.hotel.tenant.controller;

import com.thesis.hotel.domain.TenantConfig;
import com.thesis.hotel.tenant.service.TenantService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/tenants")
public class TenantController {

    private final TenantService tenantService;

    public TenantController(TenantService tenantService) {
        this.tenantService = tenantService;
    }

    /**
     * Returns resolved config for a tenant.
     */
    @GetMapping("/{id}/config")
    public TenantConfig getConfig(@PathVariable String id) {
        return tenantService.getConfig(id);
    }

    /**
     * Returns the PostgreSQL schema name for a tenant.
     */
    @GetMapping("/{id}/schema")
    public String getSchema(@PathVariable String id) {
        return tenantService.getSchemaName(id);
    }
}
