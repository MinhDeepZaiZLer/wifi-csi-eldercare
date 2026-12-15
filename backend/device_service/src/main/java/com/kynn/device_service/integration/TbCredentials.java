package com.kynn.device_service.integration;

import java.util.UUID;

/**
 * Anh xa response DeviceCredentials cua ThingsBoard.
 */
public record TbCredentials(
        UUID id,
        UUID deviceId,
        String credentialsType,
        String credentialsId,
        String credentialsValue
) {
}
