package com.kynn.monitoring_service.dto.response;

import java.time.Instant;
import java.util.UUID;

public record WebhookAckResponse(
        String messageId,
        UUID deviceId,
        String status,
        Instant processedAt
) {}
