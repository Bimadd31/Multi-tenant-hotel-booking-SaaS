package com.thesis.hotel.hook.handler;

import com.thesis.hotel.domain.BookingEvent;
import com.thesis.hotel.domain.TenantConfig;
import com.thesis.hotel.hook.client.TenantServiceClient;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.util.UUID;
import java.util.function.Function;

/**
 * Handles loyalty updates from booking events.
 * Same logic is used in both V1 and V2 runtimes.
 */
@Component
public class BookingEventHandler implements Function<BookingEvent, Void> {

    private static final Logger log = LoggerFactory.getLogger(BookingEventHandler.class);

    private final TenantServiceClient tenantClient;
    private final JdbcTemplate jdbcTemplate;

    public BookingEventHandler(TenantServiceClient tenantClient,
                               JdbcTemplate jdbcTemplate) {
        this.tenantClient = tenantClient;
        this.jdbcTemplate = jdbcTemplate;
    }

    @Override
    public Void apply(BookingEvent event) {
        TenantConfig config = tenantClient.getConfig(event.tenantId());

        if (!config.loyaltyEnabled()) {
            return null;
        }

        String schema = event.tenantId().replace('-', '_');

        jdbcTemplate.execute((Connection conn) -> {
            conn.createStatement().execute("SET search_path TO " + schema);
            try {
                // Read guest stats.
                Integer totalBookings = readTotalBookings(conn, event.guestId());
                if (totalBookings == null) {
                    log.warn("[HOOK] Guest not found: guestId={}", event.guestId());
                    return null;
                }

                int loyaltyPts = totalBookings * 10;
                String tier = loyaltyPts > 500 ? "gold"
                    : loyaltyPts > 100 ? "silver"
                    : "bronze";

                // Persist current loyalty state.
                String json = String.format(
                    "{\"loyalty_pts\": %d, \"guest_tier\": \"%s\"}", loyaltyPts, tier);

                PreparedStatement ps = conn.prepareStatement(
                    "UPDATE guests SET ext_data = ?::jsonb, updated_at = now() WHERE id = ?");
                ps.setString(1, json);
                ps.setObject(2, event.guestId());
                ps.executeUpdate();

                log.info("[HOOK] loyalty updated: guestId={} pts={} tier={} tenant={}",
                    event.guestId(), loyaltyPts, tier, event.tenantId());

            } finally {
                conn.createStatement().execute("SET search_path TO public");
            }
            return null;
        });

        return null;
    }

    private Integer readTotalBookings(Connection conn, UUID guestId)
            throws java.sql.SQLException {
        PreparedStatement ps = conn.prepareStatement(
            "SELECT total_bookings FROM guests WHERE id = ?");
        ps.setObject(1, guestId);
        var rs = ps.executeQuery();
        if (!rs.next()) return null;
        return rs.getInt("total_bookings");
    }
}
