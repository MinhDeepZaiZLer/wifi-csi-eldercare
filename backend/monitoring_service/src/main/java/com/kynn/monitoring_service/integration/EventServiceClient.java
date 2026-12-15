package com.kynn.monitoring_service.integration;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

import java.time.Instant;
import java.util.UUID;

@Component
public class EventServiceClient {

    private static final Logger log = LoggerFactory.getLogger(EventServiceClient.class);
    private final RestClient restClient;

    public EventServiceClient(RestClient.Builder builder) {
        this.restClient = builder.baseUrl("http://event-service").build();
    }

    public void publishFallSignal(UUID deviceId, Instant detectedAt, String messageId) {
        try {
            restClient.post()
                    .uri("/internal/events/fall-signals")
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(new FallSignalPayload(deviceId, detectedAt, messageId))
                    .retrieve()
                    .toBodilessEntity();
        } catch (Exception ex) {
            log.warn("Failed to publish FALL signal to event-service (deviceId={}, messageId={}): {}",
                    deviceId, messageId, ex.getMessage());
        }
    }

    public record FallSignalPayload(UUID deviceId, Instant detectedAt, String messageId) {}
}
