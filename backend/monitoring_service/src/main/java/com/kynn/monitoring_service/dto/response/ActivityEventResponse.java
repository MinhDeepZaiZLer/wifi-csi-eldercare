package com.kynn.monitoring_service.dto.response;

import com.kynn.monitoring_service.entity.ActivityEvent;

import java.time.Instant;
import java.util.UUID;

public record ActivityEventResponse(
        UUID id,
        UUID deviceId,
        String activity,
        Instant occurredAt,
        Instant receivedAt,
        String messageId
) {
    public static ActivityEventResponse from(ActivityEvent event) {
        return new ActivityEventResponse(
                event.getId(),
                event.getDeviceId(),
                event.getActivity(),
                event.getOccurredAt(),
                event.getReceivedAt(),
                event.getMessageId());
    }
}
