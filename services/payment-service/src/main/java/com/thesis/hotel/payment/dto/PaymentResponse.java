package com.thesis.hotel.payment.dto;

import java.time.Instant;
import java.util.UUID;

public record PaymentResponse(
    String  status,
    UUID    transactionId,   // null when status = "declined"
    Instant processedAt
) {}
