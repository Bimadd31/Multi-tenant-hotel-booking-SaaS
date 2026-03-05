package com.thesis.hotel.booking.client;

import com.thesis.hotel.booking.dto.AvailabilityResponse;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestParam;

import java.time.LocalDate;
import java.util.UUID;

@FeignClient(name = "property-service", url = "${property.service.url}")
public interface PropertyServiceClient {

    @GetMapping("/rooms/{roomId}/availability")
    AvailabilityResponse checkAvailability(
            @RequestHeader("X-Tenant-ID")                                  String    tenantId,
            @PathVariable("roomId")                                        UUID      roomId,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE)   LocalDate checkIn,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE)   LocalDate checkOut);
}
