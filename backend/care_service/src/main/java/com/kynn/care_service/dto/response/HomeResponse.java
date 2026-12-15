package com.kynn.care_service.dto.response;

import com.kynn.care_service.entity.Home;

import java.time.Instant;
import java.util.UUID;

public record HomeResponse(
        UUID id,
        UUID elderlyId,
        String name,
        String address,
        String description,
        Instant createdAt,
        Instant updatedAt
) {
    public static HomeResponse from(Home h) {
        if (h == null) {
            return null;
        }
        return new HomeResponse(
                h.getId(), h.getElderlyId(), h.getName(), h.getAddress(),
                h.getDescription(), h.getCreatedAt(), h.getUpdatedAt());
    }
}
