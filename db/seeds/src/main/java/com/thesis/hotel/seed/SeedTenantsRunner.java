package com.thesis.hotel.seed;

import org.flywaydb.core.Flyway;

import javax.sql.DataSource;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.SQLException;
import java.util.List;
import java.util.UUID;

/**
 * Runs tenant schema migrations and inserts seed rooms.
 * Can be used from a one-off job or local CLI.
 */
public class SeedTenantsRunner {

    private static final List<TenantSchema> TENANTS = List.of(
        new TenantSchema("tenant-a", "tenant_a", UUID.fromString("a0000000-0000-0000-0000-000000000001")),
        new TenantSchema("tenant-b", "tenant_b", UUID.fromString("b0000000-0000-0000-0000-000000000001")),
        new TenantSchema("tenant-c", "tenant_c", UUID.fromString("c0000000-0000-0000-0000-000000000001"))
    );

    private static final String[] ROOM_TYPES = {
        "single", "double", "double", "suite",
        "single", "double", "double", "suite", "single", "double"
    };

    private final DataSource dataSource;

    public SeedTenantsRunner(DataSource dataSource) {
        this.dataSource = dataSource;
    }

    public void run() {
        for (TenantSchema tenant : TENANTS) {
            migrateSchema(tenant);
            seedRooms(tenant);
        }
    }

    private void migrateSchema(TenantSchema tenant) {
        Flyway flyway = Flyway.configure()
            .dataSource(dataSource)
            .schemas(tenant.schemaName())
            .locations("classpath:db/migration/tenant")
            .placeholders(java.util.Map.of("tenantSchema", tenant.schemaName()))
            .baselineOnMigrate(false)
            .load();
        flyway.migrate();
        System.out.printf("[seed] Migrated schema: %s%n", tenant.schemaName());
    }

    private void seedRooms(TenantSchema tenant) {
        String sql = """
            INSERT INTO rooms (id, property_id, room_number, room_type, price_per_night, is_available)
            VALUES (?, ?, ?, ?, ?, true)
            ON CONFLICT (id) DO NOTHING
            """;

        try (Connection conn = dataSource.getConnection()) {
            conn.createStatement().execute("SET search_path TO " + tenant.schemaName());
            try (PreparedStatement ps = conn.prepareStatement(sql)) {
                for (int i = 1; i <= 10; i++) {
                    ps.setObject(1, UUID.randomUUID());
                    ps.setObject(2, tenant.propertyId());
                    ps.setString(3, String.format("%03d", i));
                    ps.setString(4, ROOM_TYPES[i - 1]);
                    ps.setBigDecimal(5, java.math.BigDecimal.valueOf(80 + (i * 10)));
                    ps.addBatch();
                }
                ps.executeBatch();
            }
        } catch (SQLException e) {
            throw new RuntimeException("Failed to seed rooms for " + tenant.schemaName(), e);
        }
        System.out.printf("[seed] Inserted 10 rooms into schema: %s%n", tenant.schemaName());
    }

    record TenantSchema(String tenantId, String schemaName, UUID propertyId) {}
}
