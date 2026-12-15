package com.kynn.care_service.integration;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

import java.util.Map;
import java.util.UUID;

@Component
@ConditionalOnProperty(name = "app.medication.hardware-sync-enabled", havingValue = "false", matchIfMissing = true)
public class SoftwareOnlyHardwareChannel implements MedicationHardwareChannel {

    @Override
    public boolean isEnabled() {
        return false;
    }

    @Override
    public ChannelDispatchResult dispatchSchedule(UUID thingsboardDeviceId, Map<String, Object> payload) {
        return new ChannelDispatchResult("SKIPPED", "Hardware medication sync is disabled (software-only mode)");
    }
}
