package com.thesis.hotel.invoice.messaging;

import com.thesis.hotel.domain.BookingEvent;
import com.thesis.hotel.invoice.handler.BookingEventHandler;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

/**
 * V1 RabbitMQ entry point.
 */
@Component
public class RabbitMQConsumer {

    private static final Logger log = LoggerFactory.getLogger(RabbitMQConsumer.class);

    private final BookingEventHandler handler;

    public RabbitMQConsumer(BookingEventHandler handler) {
        this.handler = handler;
    }

    @RabbitListener(queues = "${rabbitmq.queue.name:invoice-queue}")
    public void onMessage(BookingEvent event) {
        log.debug("[INVOICE] Received BookingEvent bookingId={} tenant={}",
            event.bookingId(), event.tenantId());
        handler.apply(event);
    }
}
