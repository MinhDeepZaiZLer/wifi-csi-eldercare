package com.kynn.care_service.dto.request;

import java.time.Instant;
import java.util.UUID;

/**
 * Body webhook từ ThingsBoard Rule Engine.
 * scheduledAt tùy chọn — dùng làm khóa idempotent (scheduleId, scheduledAt).
 */
public record ThingsBoardConfirmationRequest(
        String messageId,
        UUID deviceId,
        String eventType,
        UUID scheduleId,
        Instant confirmedAt,
        Instant scheduledAt,
        String result
) {
}
