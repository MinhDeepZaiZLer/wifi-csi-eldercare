package com.kynn.care_service.dto.request;

import jakarta.validation.constraints.NotBlank;

/** Một mốc nhắc uống thuốc trong lịch. */
public record ReminderRequest(
        @NotBlank(message = "time is required (HH:mm)")
        String time,

        String repeatRule,

        Boolean enabled
) {
}
