package com.thesis.hotel.booking.messaging;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.thesis.hotel.domain.BookingEvent;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;
import software.amazon.awssdk.services.sqs.SqsClient;
import software.amazon.awssdk.services.sqs.model.MessageAttributeValue;
import software.amazon.awssdk.services.sqs.model.SendMessageRequest;

import java.util.Map;

/**
 * V2 publisher implementation for SQS.
 */
@Component
@ConditionalOnProperty(name = "broker.type", havingValue = "sqs")
public class SQSPublisher implements BookingEventPublisher {

    private static final Logger log = LoggerFactory.getLogger(SQSPublisher.class);

    private final SqsClient sqsClient;
    private final ObjectMapper objectMapper;

    @Value("${sqs.notification.queue.url}")
    private String notificationQueueUrl;

    @Value("${sqs.invoice.queue.url}")
    private String invoiceQueueUrl;

    @Value("${sqs.hook.queue.url}")
    private String hookQueueUrl;

    public SQSPublisher(SqsClient sqsClient, ObjectMapper objectMapper) {
        this.sqsClient = sqsClient;
        this.objectMapper = objectMapper;
    }

    @Override
    public void publish(BookingEvent event) {
        try {
            String body = objectMapper.writeValueAsString(event);

            Map<String, MessageAttributeValue> attrs = Map.of(
                "tenantId", MessageAttributeValue.builder()
                    .dataType("String")
                    .stringValue(event.tenantId())
                    .build()
            );

            sendToQueue(notificationQueueUrl, body, attrs, event);
            sendToQueue(invoiceQueueUrl,       body, attrs, event);
            sendToQueue(hookQueueUrl,          body, attrs, event);

        } catch (Exception e) {
            log.error("Failed to publish BookingConfirmed event [bookingId={}]",
                event.bookingId(), e);
        }
    }

    private void sendToQueue(String queueUrl, String body,
                             Map<String, MessageAttributeValue> attrs,
                             BookingEvent event) {
        sqsClient.sendMessage(SendMessageRequest.builder()
            .queueUrl(queueUrl)
            .messageBody(body)
            .messageAttributes(attrs)
            .build());

        log.info("Sent BookingConfirmed to {} [bookingId={}, tenant={}]",
            queueUrl, event.bookingId(), event.tenantId());
    }
}
