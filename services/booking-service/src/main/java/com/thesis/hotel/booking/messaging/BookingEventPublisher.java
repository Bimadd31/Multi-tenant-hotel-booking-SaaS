package com.thesis.hotel.booking.messaging;

import com.thesis.hotel.domain.BookingEvent;

/**
 * Publishes booking events.
 * Implementation is selected with broker.type.
 */
public interface BookingEventPublisher {

    void publish(BookingEvent event);
}
