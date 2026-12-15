package com.kynn.care_service.dto.request;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import java.time.LocalDate;
import java.util.List;

/** Body cập nhật lịch uống thuốc. */
public record MedicationScheduleUpdateRequest(
        @NotBlank(message = "medicineName is required")
        @Size(max = 255)
        String medicineName,

        @Size(max = 255)
        String dosage,

        String instructions,

        @NotNull(message = "startDate is required")
        LocalDate startDate,

        LocalDate endDate,

        @Size(max = 64)
        String timezone,

        @Pattern(regexp = "ACTIVE|PAUSED|COMPLETED|CANCELLED",
                message = "status must be ACTIVE, PAUSED, COMPLETED or CANCELLED")
        String status,

        @Valid
        List<ReminderRequest> reminders
) {
}
