package com.thesis.hotel.booking.service;

import com.thesis.hotel.booking.client.PaymentServiceClient;
import com.thesis.hotel.booking.client.PropertyServiceClient;
import com.thesis.hotel.booking.client.TenantServiceClient;
import com.thesis.hotel.booking.dto.AvailabilityResponse;
import com.thesis.hotel.booking.dto.CreateBookingRequest;
import com.thesis.hotel.booking.dto.CreateBookingResponse;
import com.thesis.hotel.booking.dto.PaymentRequest;
import com.thesis.hotel.booking.dto.PaymentResponse;
import com.thesis.hotel.booking.entity.BookingEntity;
import com.thesis.hotel.booking.messaging.BookingEventPublisher;
import com.thesis.hotel.booking.repository.GuestRepository;
import com.thesis.hotel.domain.BookingEvent;
import com.thesis.hotel.domain.TenantConfig;
import io.micrometer.core.instrument.MeterRegistry;
import io.micrometer.core.instrument.Timer;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.web.server.ResponseStatusException;

import java.util.concurrent.CompletableFuture;

import com.thesis.hotel.booking.repository.BookingRepository;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Map;
import java.util.UUID;

@Service
public class BookingService {

    private final BookingRepository bookingRepository;
    private final GuestRepository guestRepository;
    private final TenantServiceClient tenantClient;
    private final PropertyServiceClient propertyClient;
    private final PaymentServiceClient paymentClient;
    private final BookingEventPublisher publisher;
    private final MeterRegistry meterRegistry;

    public BookingService(BookingRepository bookingRepository,
                          GuestRepository guestRepository,
                          TenantServiceClient tenantClient,
                          PropertyServiceClient propertyClient,
                          PaymentServiceClient paymentClient,
                          BookingEventPublisher publisher,
                          MeterRegistry meterRegistry) {
        this.bookingRepository = bookingRepository;
        this.guestRepository = guestRepository;
        this.tenantClient = tenantClient;
        this.propertyClient = propertyClient;
        this.paymentClient = paymentClient;
        this.publisher = publisher;
        this.meterRegistry = meterRegistry;
    }

    /**
     * Booking flow: config, availability, payment, guest upsert, persist, then publish.
     * Event publish is registered in afterCommit so it only runs after DB commit.
     */
    @Transactional
    public CreateBookingResponse createBooking(CreateBookingRequest request, String tenantId) {

        Timer.Sample sample = Timer.start(meterRegistry);

        // Step 1: resolve tenant config.
        Timer.Sample configSample = Timer.start(meterRegistry);
        TenantConfig config = tenantClient.getConfig(tenantId);
        configSample.stop(meterRegistry.timer("config.resolution.duration",
            "tenant_id", tenantId));

        // Step 2: check room availability.
        AvailabilityResponse availability = propertyClient.checkAvailability(
            tenantId, request.roomId(), request.checkIn(), request.checkOut());

        if (!availability.available()) {
            recordBookingCounter(tenantId, "unavailable");
            throw new ResponseStatusException(HttpStatus.CONFLICT,
                "Room " + request.roomId() + " is not available for the requested dates");
        }

        // Step 3: simulate payment.
        UUID bookingId = UUID.randomUUID();
        long nights = ChronoUnit.DAYS.between(request.checkIn(), request.checkOut());
        BigDecimal amount = BigDecimal.valueOf(nights * 100L);

        PaymentResponse payment = paymentClient.simulate(
            tenantId,
            new PaymentRequest(bookingId, tenantId, amount, "EUR")
        );

        if (!"settled".equals(payment.status())) {
            recordBookingCounter(tenantId, "payment_declined");
            throw new ResponseStatusException(HttpStatus.PAYMENT_REQUIRED,
                "Payment declined for booking " + bookingId);
        }

        // Step 4: upsert guest.
        Timer.Sample guestSample = Timer.start(meterRegistry);
        UUID guestId = guestRepository.upsertGuest(
            request.guestEmail(), request.guestName(), request.guestPhone(), bookingId);
        guestSample.stop(meterRegistry.timer("guest.upsert.duration", "tenant_id", tenantId));

        // Step 5: build ext_data from config.
        Map<String, Object> extData = buildExtData(config, bookingId);

        // Step 6: persist booking.
        BookingEntity entity = new BookingEntity();
        entity.setId(bookingId);
        entity.setGuestId(guestId);
        entity.setRoomId(request.roomId());
        entity.setCheckIn(request.checkIn());
        entity.setCheckOut(request.checkOut());
        entity.setTotalPrice(amount);
        entity.setStatus("confirmed");
        entity.setExtData(extData);
        entity.setCreatedAt(Instant.now());
        bookingRepository.save(entity);

        // Step 7: publish event after commit.
        BookingEvent event = BookingEvent.of(
            bookingId, tenantId, guestId,
            request.guestName(), request.guestEmail(), request.guestPhone(),
            request.roomId(), request.checkIn(), request.checkOut(), amount
        );
        TransactionSynchronizationManager.registerSynchronization(
            new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    CompletableFuture.runAsync(() -> publisher.publish(event));
                }
            }
        );

        // Step 8: record metrics and return.
        sample.stop(meterRegistry.timer("booking.duration", "tenant_id", tenantId));
        recordBookingCounter(tenantId, "confirmed");

        return new CreateBookingResponse(
            bookingId, tenantId, guestId, "confirmed",
            request.roomId(), request.checkIn(), request.checkOut(),
            amount, extData, entity.getCreatedAt()
        );
    }

    /**
     * Builds booking ext_data from tenant config.
     * ref_code is written here when branded invoices are enabled.
     */
    private Map<String, Object> buildExtData(TenantConfig config, UUID bookingId) {
        if (config.isBrandedPdf()) {
            return Map.of("ref_code",
                "REF-" + bookingId.toString().substring(0, 8).toUpperCase());
        }
        return null;
    }

    private void recordBookingCounter(String tenantId, String status) {
        meterRegistry.counter("booking.requests.total",
            "tenant_id", tenantId, "status", status).increment();
    }
}
