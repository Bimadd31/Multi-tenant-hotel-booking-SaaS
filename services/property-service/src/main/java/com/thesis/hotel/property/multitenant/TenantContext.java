package com.thesis.hotel.property.multitenant;

/**
 * ThreadLocal holder for the current tenant.
 */
public final class TenantContext {

    private static final ThreadLocal<String> CURRENT = new ThreadLocal<>();

    private TenantContext() {}

    public static void set(String tenantId) { CURRENT.set(tenantId); }
    public static String get() { return CURRENT.get(); }
    public static void clear() { CURRENT.remove(); }

    /** Converts tenant-a to tenant_a for schema lookup. */
    public static String getSchema() {
        String id = CURRENT.get();
        return id != null ? id.replace('-', '_') : null;
    }
}
