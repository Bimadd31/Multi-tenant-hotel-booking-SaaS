package com.thesis.hotel.booking.dto;

import java.math.BigDecimal;
import java.util.UUID;

public record PaymentRequest(
    UUID       bookingId,
    String     tenantId,
    BigDecimal amount,
    String     currency
) {}
