package com.kynn.device_service.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import com.kynn.device_service.entity.DeviceCategory;

import java.util.UUID;

/**
 * Request tao thiet bi moi.
 */
public record CreateDeviceRequest(

        @NotBlank(message = "hardwareId khong duoc de trong")
        @Size(max = 100, message = "hardwareId toi da 100 ky tu")
        String hardwareId,

        UUID thingsboardDeviceId,

        @NotBlank(message = "deviceName khong duoc de trong")
        @Size(max = 255, message = "deviceName toi da 255 ky tu")
        String deviceName,

        @Size(max = 50, message = "deviceType toi da 50 ky tu")
        String deviceType,

        DeviceCategory deviceCategory
) {
}
