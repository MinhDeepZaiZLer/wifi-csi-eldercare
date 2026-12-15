package com.kynn.notification_service.dto.response;

import com.kynn.notification_service.entity.Notification;

import java.time.Instant;
import java.util.UUID;

public record NotificationResponse(
        UUID id,
        UUID recipientUserId,
        UUID eventId,
        String title,
        String body,
        String type,
        String status,
        Instant createdAt,
        Instant readAt
) {
    public static NotificationResponse from(Notification n) {
        return new NotificationResponse(
                n.getId(), n.getRecipientUserId(), n.getEventId(),
                n.getTitle(), n.getBody(), n.getType(), n.getStatus(),
                n.getCreatedAt(), n.getReadAt());
    }
}
