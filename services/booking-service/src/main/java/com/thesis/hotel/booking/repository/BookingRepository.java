package com.thesis.hotel.booking.repository;

import com.thesis.hotel.booking.entity.BookingEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.UUID;

public interface BookingRepository extends JpaRepository<BookingEntity, UUID> {}
