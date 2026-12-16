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

    public DeviceDto getByHardwareId(String hardwareId) {
        if (hardwareId == null || hardwareId.isBlank()) {
            return null;
        }
        try {
            return restClient.get()
                    .uri("/internal/devices/by-hardware/{hardwareId}", hardwareId)
                    .retrieve()
                    .body(DeviceDto.class);
        } catch (Exception ex) {
            log.warn("Failed to resolve device by hardwareId={}: {}", hardwareId, ex.getMessage());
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

    public UUID getCurrentRoomId(UUID deviceId) {
        try {
            RoomAssignmentDto assignment = restClient.get()
                    .uri("/internal/devices/{deviceId}/current-room", deviceId)
                    .retrieve()
                    .body(RoomAssignmentDto.class);
            return assignment != null ? assignment.roomId() : null;
        } catch (Exception ex) {
            log.warn("Failed to resolve current room for deviceId={}: {}", deviceId, ex.getMessage());
            return null;
        }
    }

    public record DeviceDto(
            UUID id,
            String hardwareId,
            UUID thingsboardDeviceId,
            String deviceName,
            String deviceType,
            String status,
            String deviceCategory) {
        public DeviceDto(
                UUID id,
                String hardwareId,
                UUID thingsboardDeviceId,
                String deviceName,
                String deviceType,
                String status) {
            this(id, hardwareId, thingsboardDeviceId, deviceName, deviceType, status, "CSI");
        }
    }
    public record RoomAssignmentDto(UUID id, UUID deviceId, UUID roomId) {}
}
