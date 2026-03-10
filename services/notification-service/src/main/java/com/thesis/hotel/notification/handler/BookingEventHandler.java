package com.thesis.hotel.notification.handler;

import com.thesis.hotel.domain.BookingEvent;
import com.thesis.hotel.domain.TenantConfig;
import com.thesis.hotel.notification.client.TenantServiceClient;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;

import java.util.function.Function;

/**
 * Sends notifications based on tenant config.
 * Shared by both V1 and V2 runtimes.
 */
@Component
public class BookingEventHandler implements Function<BookingEvent, Void> {

    private static final Logger log = LoggerFactory.getLogger(BookingEventHandler.class);

    private final TenantServiceClient tenantClient;

    public BookingEventHandler(TenantServiceClient tenantClient) {
        this.tenantClient = tenantClient;
    }

    @Override
    public Void apply(BookingEvent event) {
        TenantConfig config = tenantClient.getConfig(event.tenantId());

        if (config.isEmailEnabled()) {
            log.info("[NOTIFICATION] EMAIL → to={} subject='Booking {} confirmed' tenant={}",
                event.guestEmail(), event.bookingId(), event.tenantId());
        }

        if (config.isSmsEnabled() && event.guestPhone() != null) {
            log.info("[NOTIFICATION] SMS → to={} message='Your booking {} is confirmed' tenant={}",
                event.guestPhone(), event.bookingId(), event.tenantId());
        }

        return null;
    }
}
