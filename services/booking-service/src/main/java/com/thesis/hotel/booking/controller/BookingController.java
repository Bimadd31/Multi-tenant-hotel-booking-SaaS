package com.thesis.hotel.booking.controller;

import com.thesis.hotel.booking.dto.CreateBookingRequest;
import com.thesis.hotel.booking.dto.CreateBookingResponse;
import com.thesis.hotel.booking.service.BookingService;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/bookings")
public class BookingController {

    private final BookingService bookingService;

    public BookingController(BookingService bookingService) {
        this.bookingService = bookingService;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public CreateBookingResponse create(
            @RequestHeader("X-Tenant-ID") String tenantId,
            @RequestBody CreateBookingRequest request) {
        return bookingService.createBooking(request, tenantId);
    }
}
