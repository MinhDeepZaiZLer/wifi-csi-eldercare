package com.kynn.care_service.dto.response;

import com.kynn.care_service.entity.ElderlyProfile;

import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

public record ElderlyResponse(
        UUID id,
        String fullName,
        LocalDate dateOfBirth,
        String gender,
        String phone,
        String notes,
        String status,
        Instant createdAt,
        Instant updatedAt
) {
    public static ElderlyResponse from(ElderlyProfile e) {
        return new ElderlyResponse(
                e.getId(), e.getFullName(), e.getDateOfBirth(), e.getGender(),
                e.getPhone(), e.getNotes(), e.getStatus(), e.getCreatedAt(), e.getUpdatedAt());
    }
}
