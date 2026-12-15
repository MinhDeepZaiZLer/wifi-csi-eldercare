package com.kynn.event_service.dto.response;

import com.kynn.event_service.entity.SosEvent;

import java.time.Instant;
import java.util.UUID;

public record SosEventResponse(
        UUID id,
        UUID elderlyId,
        UUID deviceId,
        Instant triggeredAt,
        String status,
        Instant resolvedAt,
        Instant createdAt
) {
    public static SosEventResponse from(SosEvent e) {
        return new SosEventResponse(
                e.getId(), e.getElderlyId(), e.getDeviceId(),
                e.getTriggeredAt(), e.getStatus(), e.getResolvedAt(), e.getCreatedAt());
    }
}
