package com.kynn.device_service.dto;

import com.kynn.device_service.entity.DeviceCategory;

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
        DeviceCategory deviceCategory,
        String onlineStatus,
        String status,
        UUID currentRoomId,
        Instant lastConnectedAt,
        Instant createdAt,
        Instant updatedAt
) {
}
