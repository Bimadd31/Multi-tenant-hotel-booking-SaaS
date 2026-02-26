package com.thesis.hotel.property.controller;

import com.thesis.hotel.property.dto.AvailabilityResponse;
import com.thesis.hotel.property.entity.RoomEntity;
import com.thesis.hotel.property.service.PropertyService;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

@RestController
public class PropertyController {

    private final PropertyService propertyService;

    public PropertyController(PropertyService propertyService) {
        this.propertyService = propertyService;
    }

    @GetMapping("/properties/{propertyId}/rooms")
    public List<RoomEntity> getRooms(
            @PathVariable UUID propertyId,
            @RequestParam(defaultValue = "false") boolean available) {
        return propertyService.getRooms(propertyId, available);
    }

    @GetMapping("/rooms/{roomId}/availability")
    public AvailabilityResponse checkAvailability(
            @PathVariable UUID roomId,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate checkIn,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate checkOut) {
        return propertyService.checkAvailability(roomId, checkIn, checkOut);
    }
}
