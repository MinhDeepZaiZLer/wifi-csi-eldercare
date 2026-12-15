package com.kynn.event_service.dto.response;

import com.kynn.event_service.entity.FallEvent;

import java.time.Instant;
import java.util.UUID;

public record FallEventResponse(
        UUID id,
        UUID elderlyId,
        UUID roomId,
        UUID deviceId,
        Instant detectedAt,
        String status,
        String severity,
        Instant confirmedAt,
        Instant resolvedAt,
        Instant createdAt,
        Instant updatedAt
) {
    public static FallEventResponse from(FallEvent e) {
        return new FallEventResponse(
                e.getId(), e.getElderlyId(), e.getRoomId(), e.getDeviceId(),
                e.getDetectedAt(), e.getStatus(), e.getSeverity(),
                e.getConfirmedAt(), e.getResolvedAt(), e.getCreatedAt(), e.getUpdatedAt());
    }
}
