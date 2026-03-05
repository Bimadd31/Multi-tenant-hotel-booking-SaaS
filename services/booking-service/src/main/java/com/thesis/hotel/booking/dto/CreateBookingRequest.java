package com.thesis.hotel.booking.dto;

import java.time.LocalDate;
import java.util.UUID;

public record CreateBookingRequest(
    String    guestName,
    String    guestEmail,
    String    guestPhone,
    UUID      roomId,
    LocalDate checkIn,
    LocalDate checkOut
) {}
