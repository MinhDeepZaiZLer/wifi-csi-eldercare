package com.kynn.care_service.dto.response;

import com.kynn.care_service.entity.MedicationSchedule;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

public record MedicationScheduleResponse(
        UUID id,
        UUID elderlyId,
        String medicineName,
        String dosage,
        String instructions,
        LocalDate startDate,
        LocalDate endDate,
        String timezone,
        String status,
        Integer version,
        List<ReminderResponse> reminders,
        Instant createdAt,
        Instant updatedAt
) {
    public static MedicationScheduleResponse from(MedicationSchedule s, List<ReminderResponse> reminders) {
        return new MedicationScheduleResponse(
                s.getId(), s.getElderlyId(), s.getMedicineName(), s.getDosage(), s.getInstructions(),
                s.getStartDate(), s.getEndDate(), s.getTimezone(), s.getStatus(), s.getVersion(),
                reminders, s.getCreatedAt(), s.getUpdatedAt());
    }
}
