package com.kynn.device_service.integration;

import java.util.UUID;

/**
 * Anh xa mot phan response Device cua ThingsBoard.
 */
public record TbDevice(
        UUID id,
        String name,
        String type
) {
}
