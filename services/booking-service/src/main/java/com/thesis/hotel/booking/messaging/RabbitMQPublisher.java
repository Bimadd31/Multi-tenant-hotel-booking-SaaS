package com.thesis.hotel.booking.messaging;

import com.thesis.hotel.domain.BookingEvent;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.amqp.core.MessageBuilder;
import org.springframework.amqp.core.MessageProperties;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

import com.fasterxml.jackson.databind.ObjectMapper;

/**
 * V1 publisher implementation for RabbitMQ.
 */
@Component
@ConditionalOnProperty(name = "broker.type", havingValue = "rabbitmq")
public class RabbitMQPublisher implements BookingEventPublisher {

    private static final Logger log = LoggerFactory.getLogger(RabbitMQPublisher.class);

    static final String EXCHANGE = "booking.events";

    private final RabbitTemplate rabbitTemplate;
    private final ObjectMapper objectMapper;

    public RabbitMQPublisher(RabbitTemplate rabbitTemplate, ObjectMapper objectMapper) {
        this.rabbitTemplate = rabbitTemplate;
        this.objectMapper = objectMapper;
    }

    @Override
    public void publish(BookingEvent event) {
        try {
            byte[] body = objectMapper.writeValueAsBytes(event);

            MessageProperties props = new MessageProperties();
            props.setContentType(MessageProperties.CONTENT_TYPE_JSON);
            props.setHeader("tenantId", event.tenantId());

            rabbitTemplate.send(
                EXCHANGE,
                "booking.confirmed." + event.tenantId(),
                MessageBuilder.withBody(body).andProperties(props).build()
            );

            log.info("Published BookingConfirmed [bookingId={}, tenant={}]",
                event.bookingId(), event.tenantId());

        } catch (Exception e) {
            log.error("Failed to publish BookingConfirmed event [bookingId={}]",
                event.bookingId(), e);
        }
    }
}
