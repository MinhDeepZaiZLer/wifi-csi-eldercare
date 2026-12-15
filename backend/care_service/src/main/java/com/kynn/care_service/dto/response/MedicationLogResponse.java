package com.kynn.care_service.dto.response;

import com.kynn.care_service.entity.MedicationLog;

import java.time.Instant;
import java.util.UUID;

public record MedicationLogResponse(
        UUID id,
        UUID scheduleId,
        Instant scheduledAt,
        Instant confirmedAt,
        String status,
        UUID sourceDeviceId,
        String note
) {
    public static MedicationLogResponse from(MedicationLog l) {
        return new MedicationLogResponse(
                l.getId(), l.getScheduleId(), l.getScheduledAt(), l.getConfirmedAt(),
                l.getStatus(), l.getSourceDeviceId(), l.getNote());
    }
}
