package com.thesis.hotel.payment.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "payments") // schema is resolved through SET search_path
public class PaymentEntity {

    @Id
    private UUID id;

    @Column(name = "booking_id")
    private UUID bookingId;

    @Column(name = "tenant_id")
    private String tenantId;

    private BigDecimal amount;

    private String currency;

    private String status;

    @Column(name = "transaction_id")
    private UUID transactionId;

    @Column(name = "processed_at")
    private Instant processedAt;

    public void setId(UUID id) { this.id = id; }
    public void setBookingId(UUID bookingId) { this.bookingId = bookingId; }
    public void setTenantId(String tenantId) { this.tenantId = tenantId; }
    public void setAmount(BigDecimal amount) { this.amount = amount; }
    public void setCurrency(String currency) { this.currency = currency; }
    public void setStatus(String status) { this.status = status; }
    public void setTransactionId(UUID transactionId) { this.transactionId = transactionId; }
    public void setProcessedAt(Instant processedAt) { this.processedAt = processedAt; }

    public UUID getId() { return id; }
    public String getStatus() { return status; }
    public UUID getTransactionId() { return transactionId; }
    public Instant getProcessedAt() { return processedAt; }
}
