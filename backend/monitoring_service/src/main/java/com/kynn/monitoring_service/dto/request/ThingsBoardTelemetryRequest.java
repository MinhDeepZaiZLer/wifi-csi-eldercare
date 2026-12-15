package com.kynn.monitoring_service.dto.request;

import jakarta.validation.constraints.NotBlank;

import java.time.Instant;
import java.util.UUID;

public record ThingsBoardTelemetryRequest(
        @NotBlank String messageId,
        UUID deviceId,
        String hardwareId,
        @NotBlank String eventType,
        String activity,
        Instant occurredAt
) {}
