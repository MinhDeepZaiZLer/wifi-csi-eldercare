package com.kynn.care_service.service;

import com.kynn.care_service.common.exception.NotFoundException;
import com.kynn.care_service.dto.response.ReminderResponse;
import com.kynn.care_service.dto.response.SyncResultResponse;
import com.kynn.care_service.entity.MedicationDeviceSync;
import com.kynn.care_service.entity.MedicationSchedule;
import com.kynn.care_service.entity.Room;
import com.kynn.care_service.integration.DeviceServiceClient;
import com.kynn.care_service.integration.MedicationHardwareChannel;
import com.kynn.care_service.repository.HomeRepository;
import com.kynn.care_service.repository.MedicationDeviceSyncRepository;
import com.kynn.care_service.repository.MedicationReminderRepository;
import com.kynn.care_service.repository.MedicationScheduleRepository;
import com.kynn.care_service.repository.RoomRepository;
import lombok.RequiredArgsConstructor;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * Đồng bộ lịch uống thuốc xuống các thiết bị ESP32 qua ThingsBoard one-way RPC.
 * Xử lý lỗi mềm: không throw khi ThingsBoard/device-service lỗi.
 */
@Service
@RequiredArgsConstructor
public class MedicationSyncService {

    private static final Logger log = LoggerFactory.getLogger(MedicationSyncService.class);
    private static final String RPC_METHOD = "setMedicationSchedule";

    private final MedicationScheduleRepository scheduleRepository;
    private final MedicationReminderRepository reminderRepository;
    private final MedicationDeviceSyncRepository deviceSyncRepository;
    private final HomeRepository homeRepository;
    private final RoomRepository roomRepository;
    private final DeviceServiceClient deviceServiceClient;
    private final MedicationHardwareChannel hardwareChannel;

    @Transactional
    public SyncResultResponse syncSchedule(UUID scheduleId) {
        MedicationSchedule schedule = scheduleRepository.findById(scheduleId)
                .orElseThrow(() -> new NotFoundException("Medication schedule not found: " + scheduleId));

        if (!hardwareChannel.isEnabled()) {
            log.info("Bỏ qua đồng bộ phần cứng cho lịch {} vì đang ở chế độ software-only", scheduleId);
            return new SyncResultResponse(scheduleId, schedule.getVersion(), "SKIPPED_SOFTWARE_ONLY", List.of());
        }

        Map<String, Object> payload = buildPayload(schedule);

        // Lấy các phòng trong nhà của người già.
        List<UUID> roomIds = homeRepository.findByElderlyId(schedule.getElderlyId())
                .map(home -> roomRepository.findByHomeId(home.getId()).stream().map(Room::getId).toList())
                .orElse(List.of());

        List<SyncResultResponse.DeviceSyncResult> results = new ArrayList<>();
        for (UUID roomId : roomIds) {
            for (DeviceServiceClient.DeviceDto device : deviceServiceClient.getDevicesByRoom(roomId)) {
                results.add(syncDevice(schedule, device, payload));
            }
        }

        String overall = resolveOverallStatus(results);
        log.info("Đồng bộ lịch {} (version {}) tới {} thiết bị: {}", scheduleId, schedule.getVersion(), results.size(), overall);
        return new SyncResultResponse(scheduleId, schedule.getVersion(), overall, results);
    }

    private SyncResultResponse.DeviceSyncResult syncDevice(MedicationSchedule schedule,
                                                          DeviceServiceClient.DeviceDto device,
                                                          Map<String, Object> payload) {
        MedicationHardwareChannel.ChannelDispatchResult dispatch =
                hardwareChannel.dispatchSchedule(device.thingsboardDeviceId(), payload);
        upsertSyncRecord(schedule.getId(), device.id(), schedule.getVersion(), dispatch.status(), dispatch.message());
        return new SyncResultResponse.DeviceSyncResult(device.id(), device.thingsboardDeviceId(), dispatch.status(), dispatch.message());
    }

    /** Ghi/cập nhật bản ghi medication_device_syncs theo (scheduleId, deviceId, version). */
    private void upsertSyncRecord(UUID scheduleId, UUID deviceId, Integer version, String status, String message) {
        MedicationDeviceSync sync = deviceSyncRepository
                .findByScheduleIdAndDeviceIdAndVersion(scheduleId, deviceId, version)
                .orElseGet(() -> MedicationDeviceSync.builder()
                        .scheduleId(scheduleId)
                        .deviceId(deviceId)
                        .version(version)
                        .build());
        sync.setSyncStatus(status);
        if ("SENT".equals(status)) {
            sync.setSyncedAt(Instant.now());
            sync.setErrorMessage(null);
        } else {
            sync.setErrorMessage(message);
        }
        deviceSyncRepository.save(sync);
    }

    private String resolveOverallStatus(List<SyncResultResponse.DeviceSyncResult> results) {
        if (results.isEmpty()) {
            return "PENDING";
        }
        long sent = results.stream().filter(r -> "SENT".equals(r.status())).count();
        if (sent == results.size()) {
            return "SENT";
        }
        if (sent == 0) {
            return "FAILED";
        }
        return "PARTIAL";
    }

    private Map<String, Object> buildPayload(MedicationSchedule schedule) {
        List<Map<String, Object>> reminders = reminderRepository.findByScheduleId(schedule.getId()).stream()
                .map(ReminderResponse::from)
                .map(this::reminderPayload)
                .toList();

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("scheduleId", schedule.getId());
        payload.put("version", schedule.getVersion());
        payload.put("medicineName", schedule.getMedicineName());
        payload.put("dosage", schedule.getDosage());
        payload.put("timezone", schedule.getTimezone());
        payload.put("reminders", reminders);
        return payload;
    }

    private Map<String, Object> reminderPayload(ReminderResponse reminder) {
        Map<String, Object> map = new LinkedHashMap<>();
        map.put("time", reminder.time() != null ? reminder.time().toString() : null);
        map.put("repeatRule", reminder.repeatRule());
        map.put("enabled", reminder.enabled());
        return map;
    }
}
