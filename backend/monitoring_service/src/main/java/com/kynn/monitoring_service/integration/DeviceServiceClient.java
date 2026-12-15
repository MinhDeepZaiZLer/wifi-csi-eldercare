package com.kynn.monitoring_service.integration;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.core.ParameterizedTypeReference;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

import java.util.List;
import java.util.UUID;

@Component
public class DeviceServiceClient {

    private static final Logger log = LoggerFactory.getLogger(DeviceServiceClient.class);
    private final RestClient restClient;

    public DeviceServiceClient(RestClient.Builder builder) {
        this.restClient = builder.baseUrl("http://device-service").build();
    }

    public DeviceDto getByThingsboardId(UUID thingsboardDeviceId) {
        if (thingsboardDeviceId == null) {
            return null;
        }
        try {
            return restClient.get()
                    .uri("/internal/devices/by-thingsboard/{tbId}", thingsboardDeviceId)
                    .retrieve()
                    .body(DeviceDto.class);
        } catch (Exception ex) {
            log.warn("Failed to resolve device by thingsboardDeviceId={}: {}", thingsboardDeviceId, ex.getMessage());
            return null;
        }
    }

    public List<DeviceDto> getDevicesByRoom(UUID roomId) {
        try {
            List<DeviceDto> list = restClient.get()
                    .uri("/internal/rooms/{roomId}/devices", roomId)
                    .retrieve()
                    .body(new ParameterizedTypeReference<>() {});
            return list != null ? list : List.of();
        } catch (Exception ex) {
            log.warn("Failed to fetch devices for roomId={}: {}", roomId, ex.getMessage());
            return List.of();
        }
    }

    public record DeviceDto(UUID id, String hardwareId, UUID thingsboardDeviceId, String deviceName, String deviceType, String status) {}
}
