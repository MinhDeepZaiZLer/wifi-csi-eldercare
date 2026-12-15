package com.kynn.device_service.dto;

import java.time.Instant;
import java.util.UUID;

/**
 * Thong tin thiet bi tra ve cho client.
 */
public record DeviceResponse(
        UUID id,
        String hardwareId,
        UUID thingsboardDeviceId,
        String deviceName,
        String deviceType,
        String status,
        UUID currentRoomId,
        Instant lastConnectedAt,
        Instant createdAt,
        Instant updatedAt
) {
}
