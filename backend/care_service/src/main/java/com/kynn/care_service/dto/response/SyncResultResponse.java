package com.kynn.care_service.dto.response;

import java.util.List;
import java.util.UUID;

/** Kết quả đồng bộ 1 lịch uống thuốc xuống các thiết bị. */
public record SyncResultResponse(
        UUID scheduleId,
        Integer version,
        String status,
        List<DeviceSyncResult> devices
) {
    /** Kết quả đồng bộ trên từng thiết bị. */
    public record DeviceSyncResult(
            UUID deviceId,
            UUID thingsboardDeviceId,
            String status,
            String message
    ) {
    }
}
