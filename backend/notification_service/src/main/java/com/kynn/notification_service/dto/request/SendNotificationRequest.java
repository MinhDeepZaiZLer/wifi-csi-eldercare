package com.kynn.notification_service.dto.request;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;

import java.util.List;
import java.util.UUID;

public record SendNotificationRequest(
        @NotEmpty List<UUID> recipientUserIds,
        UUID eventId,
        @NotBlank String title,
        @NotBlank String body,
        @NotBlank String type
) {}
