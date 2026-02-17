package com.thesis.hotel.domain;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

/**
 * Event emitted after a booking is committed.
 * Published asynchronously by broker-specific publishers.
 */
@JsonIgnoreProperties(ignoreUnknown = true)
public record BookingEvent(
    UUID bookingId,
    String tenantId,
    UUID guestId,
    String guestName,
    String guestEmail,
    String guestPhone,
    UUID roomId,
    LocalDate checkIn,
    LocalDate checkOut,
    BigDecimal totalPrice,
    Instant occurredAt
) {

    /** Convenience factory that sets occurredAt to now. */
    public static BookingEvent of(
        UUID bookingId,
        String tenantId,
        UUID guestId,
        String guestName,
        String guestEmail,
        String guestPhone,
        UUID roomId,
        LocalDate checkIn,
        LocalDate checkOut,
        BigDecimal totalPrice
    ) {
        return new BookingEvent(
            bookingId, tenantId, guestId, guestName, guestEmail, guestPhone,
            roomId, checkIn, checkOut, totalPrice, Instant.now()
        );
    }
}
