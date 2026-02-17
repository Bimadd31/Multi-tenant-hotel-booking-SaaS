package com.thesis.hotel.domain;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;

/**
 * Resolved configuration for a tenant.
 * Returned by tenant-service and used by downstream services.
 */
@JsonIgnoreProperties(ignoreUnknown = true)
public record TenantConfig(
    String tenantId,
    String invoiceFormat,
    String notifications,
    boolean loyaltyEnabled
) {

    /** True when invoice_format is branded_pdf. */
    public boolean isBrandedPdf() {
        return "branded_pdf".equalsIgnoreCase(invoiceFormat);
    }

    /** True when email notifications are enabled. */
    public boolean isEmailEnabled() {
        return notifications != null && notifications.contains("email");
    }

    /** True when SMS notifications are enabled. */
    public boolean isSmsEnabled() {
        return notifications != null && notifications.contains("sms");
    }
}
