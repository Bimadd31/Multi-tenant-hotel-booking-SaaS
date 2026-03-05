package com.thesis.hotel.booking.dto;

import java.time.LocalDate;
import java.util.UUID;

public record AvailabilityResponse(
    UUID      roomId,
    boolean   available,
    LocalDate checkIn,
    LocalDate checkOut
) {}
