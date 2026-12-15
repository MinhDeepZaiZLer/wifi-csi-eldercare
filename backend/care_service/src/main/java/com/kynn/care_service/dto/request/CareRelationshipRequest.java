package com.kynn.care_service.dto.request;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;

import java.util.UUID;

/** Body tạo quan hệ chăm sóc. */
public record CareRelationshipRequest(
        @NotNull(message = "userId is required")
        UUID userId,

        String relationshipType,

        @Pattern(regexp = "OWNER|CAREGIVER|VIEWER", message = "permission must be OWNER, CAREGIVER or VIEWER")
        String permission
) {
}
