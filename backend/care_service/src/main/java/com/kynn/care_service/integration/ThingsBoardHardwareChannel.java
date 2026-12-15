package com.kynn.care_service.integration;

import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

import java.util.Map;
import java.util.UUID;

@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = "app.medication.hardware-sync-enabled", havingValue = "true")
public class ThingsBoardHardwareChannel implements MedicationHardwareChannel {

    private static final String RPC_METHOD = "setMedicationSchedule";
    private final ThingsBoardClient thingsBoardClient;

    @Override
    public boolean isEnabled() {
        return true;
    }

    @Override
    public ChannelDispatchResult dispatchSchedule(UUID thingsboardDeviceId, Map<String, Object> payload) {
        if (thingsboardDeviceId == null) {
            return new ChannelDispatchResult("PENDING", "Thiết bị chưa gắn ThingsBoard device id");
        }
        boolean ok = thingsBoardClient.sendOneWayRpc(thingsboardDeviceId, RPC_METHOD, payload);
        return ok
                ? new ChannelDispatchResult("SENT", null)
                : new ChannelDispatchResult("FAILED", "Gửi RPC tới ThingsBoard thất bại");
    }
}
