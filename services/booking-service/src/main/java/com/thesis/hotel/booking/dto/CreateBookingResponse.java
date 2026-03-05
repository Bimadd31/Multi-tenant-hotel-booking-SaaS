package com.thesis.hotel.booking.dto;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.Map;
import java.util.UUID;

public record CreateBookingResponse(
    UUID                bookingId,
    String              tenantId,
    UUID                guestId,
    String              status,
    UUID                roomId,
    LocalDate           checkIn,
    LocalDate           checkOut,
    BigDecimal          totalPrice,
    Map<String, Object> extData,
    Instant             createdAt
) {}
