package com.kynn.device_service.dto;

import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import java.util.UUID;

/**
 * Request cap nhat thiet bi. Cac truong null se duoc bo qua (khong cap nhat).
 */
public record UpdateDeviceRequest(

        @Size(max = 100, message = "hardwareId toi da 100 ky tu")
        String hardwareId,

        UUID thingsboardDeviceId,

        @Size(max = 255, message = "deviceName toi da 255 ky tu")
        String deviceName,

        @Size(max = 50, message = "deviceType toi da 50 ky tu")
        String deviceType,

        @Pattern(regexp = "ACTIVE|INACTIVE", message = "status chi nhan ACTIVE hoac INACTIVE")
        String status
) {
}
