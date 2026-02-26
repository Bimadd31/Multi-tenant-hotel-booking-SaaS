package com.thesis.hotel.property.repository;

import com.thesis.hotel.property.entity.RoomEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

public interface RoomRepository extends JpaRepository<RoomEntity, UUID> {

    List<RoomEntity> findByPropertyId(UUID propertyId);

    List<RoomEntity> findByPropertyIdAndAvailable(UUID propertyId, boolean available);

    /**
     * Counts confirmed bookings that overlap with [checkIn, checkOut).
     * Overlap condition: NOT (check_out <= checkIn OR check_in >= checkOut).
     */
    @Query(value = """
        SELECT COUNT(*) FROM bookings
        WHERE room_id   = :roomId
          AND status    = 'confirmed'
          AND NOT (check_out <= :checkIn OR check_in >= :checkOut)
        """, nativeQuery = true)
    long countOverlappingBookings(@Param("roomId") UUID roomId,
                                  @Param("checkIn") LocalDate checkIn,
                                  @Param("checkOut") LocalDate checkOut);
}
