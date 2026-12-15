package com.kynn.notification_service.dto.request;

import jakarta.validation.constraints.NotBlank;

public record RegisterDeviceTokenRequest(
        @NotBlank String fcmToken,
        @NotBlank String platform
) {}
