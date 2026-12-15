package com.kynn.monitoring_service.dto.response;

import com.kynn.monitoring_service.entity.DeviceLatestState;

import java.time.Instant;
import java.util.UUID;

public record DeviceStateResponse(
        UUID deviceId,
        String activity,
        String onlineStatus,
        Instant lastHeartbeatAt,
        Instant lastSeenAt,
        Instant lastActivityAt,
        Instant updatedAt
) {
    public static DeviceStateResponse from(DeviceLatestState state) {
        return new DeviceStateResponse(
                state.getDeviceId(),
                state.getActivity(),
                state.getOnlineStatus(),
                state.getLastHeartbeatAt(),
                state.getLastSeenAt(),
                state.getLastActivityAt(),
                state.getUpdatedAt());
    }
}
