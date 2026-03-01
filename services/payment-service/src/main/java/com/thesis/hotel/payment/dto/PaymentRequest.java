package com.thesis.hotel.payment.dto;

import java.math.BigDecimal;
import java.util.UUID;

public record PaymentRequest(
    UUID       bookingId,
    String     tenantId,
    BigDecimal amount,
    String     currency
) {}
