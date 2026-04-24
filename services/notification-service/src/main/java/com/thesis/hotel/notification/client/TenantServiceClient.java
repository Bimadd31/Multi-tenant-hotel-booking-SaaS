package com.thesis.hotel.notification.client;

import com.thesis.hotel.domain.TenantConfig;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;

@FeignClient(name = "tenant-service", configuration = FeignTenantConfig.class)
public interface TenantServiceClient {

    @GetMapping("/tenants/{id}/config")
    TenantConfig getConfig(@PathVariable("id") String tenantId);
}
