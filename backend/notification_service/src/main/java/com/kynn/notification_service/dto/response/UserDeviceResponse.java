package com.kynn.notification_service.dto.response;

import com.kynn.notification_service.entity.UserDevice;

import java.time.Instant;
import java.util.UUID;

public record UserDeviceResponse(
        UUID id,
        UUID userId,
        String fcmToken,
        String platform,
        String status,
        Instant lastSeenAt,
        Instant createdAt
) {
    public static UserDeviceResponse from(UserDevice d) {
        return new UserDeviceResponse(
                d.getId(), d.getUserId(), d.getFcmToken(), d.getPlatform(),
                d.getStatus(), d.getLastSeenAt(), d.getCreatedAt());
    }
}
