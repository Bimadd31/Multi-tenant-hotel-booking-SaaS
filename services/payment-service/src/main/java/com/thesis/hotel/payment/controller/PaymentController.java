package com.thesis.hotel.payment.controller;

import com.thesis.hotel.payment.dto.PaymentRequest;
import com.thesis.hotel.payment.dto.PaymentResponse;
import com.thesis.hotel.payment.service.PaymentService;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/payments")
public class PaymentController {

    private final PaymentService paymentService;

    public PaymentController(PaymentService paymentService) {
        this.paymentService = paymentService;
    }

    @PostMapping("/simulate")
    public PaymentResponse simulate(@RequestBody PaymentRequest request) {
        return paymentService.simulate(request);
    }
}
