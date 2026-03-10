package com.thesis.hotel.hook;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.cloud.openfeign.EnableFeignClients;

@SpringBootApplication
@EnableFeignClients
public class CustomizationHookServiceApplication {

    public static void main(String[] args) {
        SpringApplication.run(CustomizationHookServiceApplication.class, args);
    }
}
