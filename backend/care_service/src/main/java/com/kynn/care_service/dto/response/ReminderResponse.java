package com.kynn.care_service.dto.response;

import com.kynn.care_service.entity.MedicationReminder;

import java.time.LocalTime;
import java.util.UUID;

public record ReminderResponse(
        UUID id,
        LocalTime time,
        String repeatRule,
        Boolean enabled
) {
    public static ReminderResponse from(MedicationReminder r) {
        return new ReminderResponse(r.getId(), r.getReminderTime(), r.getRepeatRule(), r.getEnabled());
    }
}
