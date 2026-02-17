package com.thesis.hotel.domain;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.Map;
import java.util.UUID;

/**
 * Booking payload shared across service boundaries.
 * extData maps to the bookings.ext_data JSONB column.
 */
@JsonIgnoreProperties(ignoreUnknown = true)
public record BookingRecord(
    UUID bookingId,
    String tenantId,
    String guestName,
    String guestEmail,
    String guestPhone,
    UUID roomId,
    LocalDate checkIn,
    LocalDate checkOut,
    BigDecimal totalPrice,
    String status,
    Map<String, Object> extData,
    Instant createdAt
) {}
