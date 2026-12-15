package com.kynn.care_service.integration;

import java.util.Map;
import java.util.UUID;

/**
 * Cổng trừu tượng để đẩy lịch thuốc xuống phần cứng (ESP32/ThingsBoard).
 * Khi chưa dùng phần cứng: dùng SoftwareOnlyHardwareChannel (no-op).
 * Khi bật phần cứng: chỉ cần đặt app.medication.hardware-sync-enabled=true.
 */
public interface MedicationHardwareChannel {

    boolean isEnabled();

    ChannelDispatchResult dispatchSchedule(UUID thingsboardDeviceId, Map<String, Object> payload);

    record ChannelDispatchResult(String status, String message) {}
}
