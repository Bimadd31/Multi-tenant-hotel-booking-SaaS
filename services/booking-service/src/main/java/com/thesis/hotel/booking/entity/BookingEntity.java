package com.thesis.hotel.booking.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.Map;
import java.util.UUID;

@Entity
@Table(name = "bookings") // schema is resolved through SET search_path
public class BookingEntity {

    @Id
    private UUID id;

    @Column(name = "tenant_id")
    private String tenantId;

    @Column(name = "guest_id")
    private UUID guestId;

    @Column(name = "room_id")
    private UUID roomId;

    @Column(name = "check_in")
    private LocalDate checkIn;

    @Column(name = "check_out")
    private LocalDate checkOut;

    @Column(name = "total_price")
    private BigDecimal totalPrice;

    private String status;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "ext_data", columnDefinition = "jsonb")
    private Map<String, Object> extData;

    @Column(name = "created_at")
    private Instant createdAt;

    public void setId(UUID id) { this.id = id; }
    public void setTenantId(String tenantId) { this.tenantId = tenantId; }
    public void setGuestId(UUID guestId) { this.guestId = guestId; }
    public void setRoomId(UUID roomId) { this.roomId = roomId; }
    public void setCheckIn(LocalDate checkIn) { this.checkIn = checkIn; }
    public void setCheckOut(LocalDate checkOut) { this.checkOut = checkOut; }
    public void setTotalPrice(BigDecimal totalPrice) { this.totalPrice = totalPrice; }
    public void setStatus(String status) { this.status = status; }
    public void setExtData(Map<String, Object> extData) { this.extData = extData; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }

    public UUID getId() { return id; }
    public String getTenantId() { return tenantId; }
    public UUID getGuestId() { return guestId; }
    public UUID getRoomId() { return roomId; }
    public LocalDate getCheckIn() { return checkIn; }
    public LocalDate getCheckOut() { return checkOut; }
    public BigDecimal getTotalPrice() { return totalPrice; }
    public String getStatus() { return status; }
    public Map<String, Object> getExtData() { return extData; }
    public Instant getCreatedAt() { return createdAt; }
}
