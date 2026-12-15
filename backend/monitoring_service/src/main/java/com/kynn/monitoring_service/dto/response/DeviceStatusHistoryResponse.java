package com.kynn.monitoring_service.dto.response;

import com.kynn.monitoring_service.entity.DeviceStatusHistory;

import java.time.Instant;
import java.util.UUID;

public record DeviceStatusHistoryResponse(
        UUID id,
        UUID deviceId,
        String status,
        Instant occurredAt,
        Instant receivedAt,
        String messageId
) {
    public static DeviceStatusHistoryResponse from(DeviceStatusHistory history) {
        return new DeviceStatusHistoryResponse(
                history.getId(),
                history.getDeviceId(),
                history.getStatus(),
                history.getOccurredAt(),
                history.getReceivedAt(),
                history.getMessageId());
    }
}
