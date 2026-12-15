package com.kynn.device_service.dto;

import java.util.UUID;

/**
 * Thiet bi trong mot phong (dung cho endpoint public va internal).
 */
public record RoomDeviceResponse(
        UUID id,
        String hardwareId,
        UUID thingsboardDeviceId,
        String deviceName,
        String deviceType,
        String status
) {
}
