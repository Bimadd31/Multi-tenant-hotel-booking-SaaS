package com.thesis.hotel.property.multitenant;

import org.hibernate.context.spi.CurrentTenantIdentifierResolver;
import org.springframework.stereotype.Component;

@Component
public class CurrentTenantResolver implements CurrentTenantIdentifierResolver<String> {

    @Override
    public String resolveCurrentTenantIdentifier() {
        String schema = TenantContext.getSchema();
        return schema != null ? schema : "public";
    }

    @Override
    public boolean validateExistingCurrentSessions() {
        return true;
    }
}
