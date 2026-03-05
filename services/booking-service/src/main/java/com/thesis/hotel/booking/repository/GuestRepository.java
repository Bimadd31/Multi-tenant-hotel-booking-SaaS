package com.thesis.hotel.booking.repository;

import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import org.springframework.stereotype.Repository;

import java.util.UUID;

/**
 * Upserts a guest in the same transaction as the booking insert.
 */
@Repository
public class GuestRepository {

    @PersistenceContext
    private EntityManager entityManager;

    public UUID upsertGuest(String email, String name, String phone, UUID bookingId) {
        Object result = entityManager.createNativeQuery("""
                INSERT INTO guests
                    (guest_email, guest_name, guest_phone,
                     total_bookings, last_booking_id, updated_at)
                VALUES (:email, :name, :phone, 1, :bookingId, now())
                ON CONFLICT (guest_email) DO UPDATE SET
                    total_bookings = guests.total_bookings + 1,
                    last_booking_id = EXCLUDED.last_booking_id,
                    guest_name = COALESCE(EXCLUDED.guest_name,  guests.guest_name),
                    guest_phone = COALESCE(EXCLUDED.guest_phone, guests.guest_phone),
                    updated_at = now()
                RETURNING id
                """)
                .setParameter("email", email)
                .setParameter("name", name)
                .setParameter("phone", phone)
                .setParameter("bookingId", bookingId)
                .getSingleResult();
        return (UUID) result;
    }
}
