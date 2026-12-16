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
import java.util.Locale;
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
        return syncLoadedSchedule(schedule, schedule.getStatus(), schedule.getVersion());
    }

    @Transactional
    public SyncResultResponse syncDeletion(UUID scheduleId) {
        MedicationSchedule schedule = scheduleRepository.findById(scheduleId).orElse(null);
        if (schedule == null) {
            return new SyncResultResponse(scheduleId, null, "SKIPPED", List.of());
        }
        return syncLoadedSchedule(schedule, "DELETED", schedule.getVersion() + 1);
    }

    private SyncResultResponse syncLoadedSchedule(MedicationSchedule schedule,
                                                  String statusOverride,
                                                  int version) {
        UUID scheduleId = schedule.getId();
        if (!hardwareChannel.isEnabled()) {
            log.info("Bỏ qua đồng bộ phần cứng cho lịch {} vì đang ở chế độ software-only", scheduleId);
            return new SyncResultResponse(scheduleId, version, "SKIPPED_SOFTWARE_ONLY", List.of());
        }

        Map<String, Object> payload = buildPayload(schedule, statusOverride, version);

        List<UUID> roomIds = homeRepository.findByElderlyId(schedule.getElderlyId())
                .map(home -> roomRepository.findByHomeId(home.getId()).stream().map(Room::getId).toList())
                .orElse(List.of());

        List<DeviceServiceClient.DeviceDto> roomDevices = new ArrayList<>();
        for (UUID roomId : roomIds) {
            roomDevices.addAll(deviceServiceClient.getDevicesByRoom(roomId));
        }
        List<DeviceServiceClient.DeviceDto> targets = selectReminderDevices(roomDevices);

        Map<UUID, DeviceServiceClient.DeviceDto> uniqueTargets = new LinkedHashMap<>();
        for (DeviceServiceClient.DeviceDto device : targets) {
            if (device != null && device.id() != null) {
                uniqueTargets.putIfAbsent(device.id(), device);
            }
        }

        List<SyncResultResponse.DeviceSyncResult> results = new ArrayList<>();
        for (DeviceServiceClient.DeviceDto device : uniqueTargets.values()) {
            results.add(syncDevice(schedule, device, payload, version));
        }

        String overall = resolveOverallStatus(results);
        log.info("Đồng bộ lịch {} (version {}, status={}) tới {} thiết bị: {}",
                scheduleId, version, statusOverride, results.size(), overall);
        return new SyncResultResponse(scheduleId, version, overall, results);
    }

    private List<DeviceServiceClient.DeviceDto> selectReminderDevices(List<DeviceServiceClient.DeviceDto> devices) {
        List<DeviceServiceClient.DeviceDto> candidates = devices.stream()
                .filter(this::isReminderCandidate)
                .toList();
        return candidates.isEmpty() ? devices : candidates;
    }

    private boolean isReminderCandidate(DeviceServiceClient.DeviceDto device) {
        if (device == null) {
            return false;
        }
        String type = device.deviceType() == null ? "" : device.deviceType().trim().toUpperCase(Locale.ROOT);
        String hardwareId = device.hardwareId() == null ? "" : device.hardwareId().trim().toUpperCase(Locale.ROOT);
        if (type.contains("REMINDER") || type.contains("MEDICATION") || type.contains("MED")) {
            return true;
        }
        if (hardwareId.contains("REMINDER") || hardwareId.contains("MEDICATION")) {
            return true;
        }
        return !type.contains("CSI");
    }

    private SyncResultResponse.DeviceSyncResult syncDevice(MedicationSchedule schedule,
                                                          DeviceServiceClient.DeviceDto device,
                                                          Map<String, Object> payload,
                                                          int version) {
        MedicationHardwareChannel.ChannelDispatchResult dispatch =
                hardwareChannel.dispatchSchedule(device.thingsboardDeviceId(), payload);
        upsertSyncRecord(schedule.getId(), device.id(), version, dispatch.status(), dispatch.message());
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

    private Map<String, Object> buildPayload(MedicationSchedule schedule, String status, int version) {
        List<Map<String, Object>> reminders = "DELETED".equalsIgnoreCase(status)
                ? List.of()
                : reminderRepository.findByScheduleId(schedule.getId()).stream()
                        .map(ReminderResponse::from)
                        .map(this::reminderPayload)
                        .toList();

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("scheduleId", schedule.getId());
        payload.put("version", version);
        payload.put("status", status);
        payload.put("medicineName", schedule.getMedicineName());
        payload.put("dosage", schedule.getDosage());
        payload.put("instructions", schedule.getInstructions());
        payload.put("startDate", schedule.getStartDate() != null ? schedule.getStartDate().toString() : null);
        payload.put("endDate", schedule.getEndDate() != null ? schedule.getEndDate().toString() : null);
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
