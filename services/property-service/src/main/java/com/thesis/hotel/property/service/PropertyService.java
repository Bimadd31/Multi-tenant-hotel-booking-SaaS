package com.thesis.hotel.property.service;

import com.thesis.hotel.property.dto.AvailabilityResponse;
import com.thesis.hotel.property.entity.RoomEntity;
import com.thesis.hotel.property.repository.RoomRepository;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

@Service
@Transactional(readOnly = true)
public class PropertyService {

    private final RoomRepository roomRepository;

    public PropertyService(RoomRepository roomRepository) {
        this.roomRepository = roomRepository;
    }

    public List<RoomEntity> getRooms(UUID propertyId, boolean availableOnly) {
        if (availableOnly) {
            return roomRepository.findByPropertyIdAndAvailable(propertyId, true);
        }
        return roomRepository.findByPropertyId(propertyId);
    }

    public AvailabilityResponse checkAvailability(UUID roomId, LocalDate checkIn, LocalDate checkOut) {
        if (!checkOut.isAfter(checkIn)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
                "checkOut must be after checkIn");
        }

        roomRepository.findById(roomId)
            .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND,
                "Room not found: " + roomId));

        long overlapping = roomRepository.countOverlappingBookings(roomId, checkIn, checkOut);
        return new AvailabilityResponse(roomId, overlapping == 0, checkIn, checkOut);
    }
}
