package com.kynn.event_service.integration;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

import java.util.UUID;

@Component
public class DeviceServiceClient {

    private static final Logger log = LoggerFactory.getLogger(DeviceServiceClient.class);
    private final RestClient restClient;

    public DeviceServiceClient(RestClient.Builder builder) {
        this.restClient = builder.baseUrl("http://device-service").build();
    }

    public UUID getCurrentRoomId(UUID deviceId) {
        try {
            RoomAssignmentDto dto = restClient.get()
                    .uri("/internal/devices/{deviceId}/current-room", deviceId)
                    .retrieve()
                    .body(RoomAssignmentDto.class);
            return dto != null ? dto.roomId() : null;
        } catch (Exception ex) {
            log.warn("Failed to resolve current room for deviceId={}: {}", deviceId, ex.getMessage());
            return null;
        }
    }

    public record RoomAssignmentDto(UUID deviceId, UUID roomId) {}
}
