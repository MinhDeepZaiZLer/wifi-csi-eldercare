package com.kynn.care_service.dto.response;

import com.kynn.care_service.entity.CareRelationship;

import java.util.UUID;

/** Thông tin caregiver (dùng cho API nội bộ). */
public record CaregiverInfoResponse(
        UUID userId,
        String relationshipType,
        String permission
) {
    public static CaregiverInfoResponse from(CareRelationship c) {
        return new CaregiverInfoResponse(c.getUserId(), c.getRelationshipType(), c.getPermission());
    }
}
