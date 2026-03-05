package com.thesis.hotel.booking.client;

import com.thesis.hotel.booking.dto.PaymentRequest;
import com.thesis.hotel.booking.dto.PaymentResponse;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;

@FeignClient(name = "payment-service", url = "${payment.service.url}")
public interface PaymentServiceClient {

    @PostMapping("/payments/simulate")
    PaymentResponse simulate(
            @RequestHeader("X-Tenant-ID") String tenantId,
            @RequestBody PaymentRequest request);
}
