package com.kynn.event_service.dto.request;

import jakarta.validation.constraints.NotNull;

import java.time.Instant;
import java.util.UUID;

public record FallSignalRequest(
        @NotNull UUID deviceId,
        Instant detectedAt,
        String messageId
) {}
