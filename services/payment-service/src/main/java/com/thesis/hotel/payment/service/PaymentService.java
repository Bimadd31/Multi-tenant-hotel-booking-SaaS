package com.thesis.hotel.payment.service;

import com.thesis.hotel.payment.dto.PaymentRequest;
import com.thesis.hotel.payment.dto.PaymentResponse;
import com.thesis.hotel.payment.entity.PaymentEntity;
import com.thesis.hotel.payment.repository.PaymentRepository;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.math.BigDecimal;
import java.security.SecureRandom;
import java.time.Instant;
import java.util.UUID;

@Service
public class PaymentService {

    private static final double SETTLE_PROBABILITY = 0.97;
    private static final SecureRandom RANDOM = new SecureRandom();

    private final PaymentRepository paymentRepository;

    public PaymentService(PaymentRepository paymentRepository) {
        this.paymentRepository = paymentRepository;
    }

    @Transactional
    public PaymentResponse simulate(PaymentRequest request) {

        // 1. Validate
        if (request.amount() == null || request.amount().compareTo(BigDecimal.ZERO) <= 0) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "amount must be > 0");
        }

        // 2. Simulate processor latency: 80–200 ms
        sleepMillis(80 + RANDOM.nextInt(121));

        // 3. Determine outcome
        boolean settled       = RANDOM.nextDouble() < SETTLE_PROBABILITY;
        String  status        = settled ? "settled" : "declined";
        UUID    transactionId = settled ? UUID.randomUUID() : null;
        Instant processedAt   = Instant.now();

        // 4. Persist into {tenant_schema}.payments (schema set by TenantFilter)
        PaymentEntity entity = new PaymentEntity();
        entity.setId(UUID.randomUUID());
        entity.setBookingId(request.bookingId());
        entity.setTenantId(request.tenantId());
        entity.setAmount(request.amount());
        entity.setCurrency(request.currency() != null ? request.currency() : "EUR");
        entity.setStatus(status);
        entity.setTransactionId(transactionId);
        entity.setProcessedAt(processedAt);
        paymentRepository.save(entity);

        // 5. Return
        return new PaymentResponse(status, transactionId, processedAt);
    }

    private void sleepMillis(long ms) {
        try {
            Thread.sleep(ms);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        }
    }
}
