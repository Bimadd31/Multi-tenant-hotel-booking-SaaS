package com.thesis.hotel.invoice.handler;

import com.thesis.hotel.domain.BookingEvent;
import com.thesis.hotel.domain.TenantConfig;
import com.thesis.hotel.invoice.client.TenantServiceClient;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import software.amazon.awssdk.core.sync.RequestBody;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.model.PutObjectRequest;

import java.util.function.Function;

/**
 * Handles invoice processing for booking events.
 * Shared by both V1 and V2 runtimes.
 */
@Component
public class BookingEventHandler implements Function<BookingEvent, Void> {

    private static final Logger log = LoggerFactory.getLogger(BookingEventHandler.class);

    private final TenantServiceClient tenantClient;
    private final InvoiceGenerator invoiceGenerator;
    private final S3Client s3Client;

    @Value("${s3.bucket:invoices-local}")
    private String bucket;

    public BookingEventHandler(TenantServiceClient tenantClient,
                               InvoiceGenerator invoiceGenerator,
                               S3Client s3Client) {
        this.tenantClient = tenantClient;
        this.invoiceGenerator = invoiceGenerator;
        this.s3Client = s3Client;
    }

    @Override
    public Void apply(BookingEvent event) {
        TenantConfig config = tenantClient.getConfig(event.tenantId());

        if (!config.isBrandedPdf()) {
            log.info("[INVOICE] Basic invoice (no PDF) for booking={} tenant={}",
                event.bookingId(), event.tenantId());
            return null;
        }

        try {
            byte[] pdf = invoiceGenerator.generate(event);
            String key = "invoices/" + event.tenantId() + "/" + event.bookingId() + ".pdf";

            s3Client.putObject(
                PutObjectRequest.builder()
                    .bucket(bucket)
                    .key(key)
                    .contentType("application/pdf")
                    .build(),
                RequestBody.fromBytes(pdf)
            );

            log.info("[INVOICE] Branded PDF uploaded s3://{}/{} tenant={}",
                bucket, key, event.tenantId());

        } catch (Exception e) {
            log.error("[INVOICE] Failed to generate/upload PDF for booking={} tenant={}",
                event.bookingId(), event.tenantId(), e);
        }

        return null;
    }
}
