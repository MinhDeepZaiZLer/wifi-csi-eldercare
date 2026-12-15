package com.kynn.device_service.dto;

import java.time.Instant;
import java.util.UUID;

/**
 * Mot ban ghi lich su gan phong cua thiet bi.
 */
public record DeviceAssignmentResponse(
        UUID id,
        UUID deviceId,
        UUID roomId,
        Instant assignedAt,
        Instant unassignedAt,
        boolean active
) {
}
