package com.thesis.hotel.booking.config;

import org.springframework.amqp.core.TopicExchange;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * Declares the booking.events exchange used by the V1 publisher.
 */
@Configuration
@ConditionalOnProperty(name = "broker.type", havingValue = "rabbitmq", matchIfMissing = true)
public class RabbitConfig {

    @Bean
    public TopicExchange bookingEventsExchange() {
        return new TopicExchange("booking.events");
    }
}
