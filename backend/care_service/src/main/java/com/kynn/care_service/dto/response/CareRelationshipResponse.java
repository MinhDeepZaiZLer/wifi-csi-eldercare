package com.kynn.care_service.dto.response;

import com.kynn.care_service.entity.CareRelationship;

import java.time.Instant;
import java.util.UUID;

public record CareRelationshipResponse(
        UUID id,
        UUID userId,
        UUID elderlyId,
        String relationshipType,
        String permission,
        String status,
        Instant createdAt,
        Instant endedAt
) {
    public static CareRelationshipResponse from(CareRelationship c) {
        return new CareRelationshipResponse(
                c.getId(), c.getUserId(), c.getElderlyId(), c.getRelationshipType(),
                c.getPermission(), c.getStatus(), c.getCreatedAt(), c.getEndedAt());
    }
}
