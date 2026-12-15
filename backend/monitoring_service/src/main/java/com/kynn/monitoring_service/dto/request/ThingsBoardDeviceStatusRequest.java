package com.kynn.monitoring_service.dto.request;

import jakarta.validation.constraints.NotBlank;

import java.time.Instant;
import java.util.UUID;

public record ThingsBoardDeviceStatusRequest(
        @NotBlank String messageId,
        UUID deviceId,
        @NotBlank String eventType,
        @NotBlank String status,
        Instant occurredAt
) {}
