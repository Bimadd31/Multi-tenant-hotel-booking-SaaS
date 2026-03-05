package com.thesis.hotel.booking.dto;

import java.time.Instant;
import java.util.UUID;

public record PaymentResponse(
    String  status,
    UUID    transactionId,
    Instant processedAt
) {}
