package com.thesis.hotel.notification.client;

import feign.RequestInterceptor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class FeignTenantConfig {

    @Value("${tenant.service.url}")
    private String tenantServiceUrl;

    @Bean
    RequestInterceptor tenantServiceUrlInterceptor() {
        return template -> template.target(tenantServiceUrl);
    }
}
