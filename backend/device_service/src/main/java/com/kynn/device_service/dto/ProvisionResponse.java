package com.kynn.device_service.dto;

import java.util.UUID;

/**
 * Ket qua provision thiet bi len ThingsBoard.
 * provisioned=false khi ThingsBoard khong kha dung (xu ly mem, khong nem loi).
 */
public record ProvisionResponse(
        boolean provisioned,
        UUID thingsboardDeviceId,
        String credentialsId,
        String credentialsType,
        String credentialsValue,
        String message
) {
}
