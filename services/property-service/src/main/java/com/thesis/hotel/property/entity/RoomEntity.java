package com.thesis.hotel.property.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.math.BigDecimal;
import java.util.UUID;

@Entity
@Table(name = "rooms") // schema is resolved through SET search_path
public class RoomEntity {

    @Id
    private UUID id;

    @Column(name = "property_id")
    private UUID propertyId;

    @Column(name = "room_number")
    private String roomNumber;

    @Column(name = "room_type")
    private String roomType;

    @Column(name = "price_per_night")
    private BigDecimal pricePerNight;

    @Column(name = "is_available")
    private boolean available;

    public UUID getId() { return id; }
    public UUID getPropertyId() { return propertyId; }
    public String getRoomNumber() { return roomNumber; }
    public String getRoomType() { return roomType; }
    public BigDecimal getPricePerNight() { return pricePerNight; }
    public boolean isAvailable() { return available; }

    public void setAvailable(boolean available) { this.available = available; }
}
