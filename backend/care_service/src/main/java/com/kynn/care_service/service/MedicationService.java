package com.kynn.care_service.service;

import com.kynn.care_service.common.exception.NotFoundException;
import com.kynn.care_service.dto.request.ConfirmMedicationRequest;
import com.kynn.care_service.dto.request.MedicationScheduleRequest;
import com.kynn.care_service.dto.request.MedicationScheduleUpdateRequest;
import com.kynn.care_service.dto.request.ReminderRequest;
import com.kynn.care_service.dto.request.ThingsBoardConfirmationRequest;
import com.kynn.care_service.dto.response.MedicationLogResponse;
import com.kynn.care_service.dto.response.MedicationScheduleResponse;
import com.kynn.care_service.dto.response.ReminderResponse;
import com.kynn.care_service.entity.MedicationLog;
import com.kynn.care_service.entity.MedicationReminder;
import com.kynn.care_service.entity.MedicationSchedule;
import com.kynn.care_service.repository.ElderlyProfileRepository;
import com.kynn.care_service.repository.MedicationLogRepository;
import com.kynn.care_service.repository.MedicationReminderRepository;
import com.kynn.care_service.repository.MedicationScheduleRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class MedicationService {

    private static final String STATUS_ACTIVE = "ACTIVE";
    private static final String DEFAULT_TIMEZONE = "Asia/Ho_Chi_Minh";
    private static final String DEFAULT_REPEAT_RULE = "DAILY";

    private final MedicationScheduleRepository scheduleRepository;
    private final MedicationReminderRepository reminderRepository;
    private final MedicationLogRepository logRepository;
    private final ElderlyProfileRepository elderlyProfileRepository;
    private final MedicationSyncService medicationSyncService;

    @Transactional
    public MedicationScheduleResponse create(UUID elderlyId, MedicationScheduleRequest request) {
        elderlyProfileRepository.findById(elderlyId)
                .orElseThrow(() -> new NotFoundException("Elderly profile not found: " + elderlyId));

        MedicationSchedule schedule = MedicationSchedule.builder()
                .elderlyId(elderlyId)
                .medicineName(request.medicineName())
                .dosage(request.dosage())
                .instructions(request.instructions())
                .startDate(request.startDate())
                .endDate(request.endDate())
                .timezone(request.timezone() != null ? request.timezone() : DEFAULT_TIMEZONE)
                .status(STATUS_ACTIVE)
                .version(0)
                .build();
        schedule = scheduleRepository.save(schedule);
        saveReminders(schedule.getId(), request.reminders());
        medicationSyncService.syncSchedule(schedule.getId());
        return toResponse(schedule);
    }

    @Transactional(readOnly = true)
    public List<MedicationScheduleResponse> listByElderly(UUID elderlyId) {
        elderlyProfileRepository.findById(elderlyId)
                .orElseThrow(() -> new NotFoundException("Elderly profile not found: " + elderlyId));
        return scheduleRepository.findByElderlyIdOrderByCreatedAtDesc(elderlyId).stream()
                .map(this::toResponse)
                .toList();
    }

    @Transactional(readOnly = true)
    public MedicationScheduleResponse get(UUID scheduleId) {
        return toResponse(getEntity(scheduleId));
    }

    @Transactional
    public MedicationScheduleResponse update(UUID scheduleId, MedicationScheduleUpdateRequest request) {
        MedicationSchedule schedule = getEntity(scheduleId);
        schedule.setMedicineName(request.medicineName());
        schedule.setDosage(request.dosage());
        schedule.setInstructions(request.instructions());
        schedule.setStartDate(request.startDate());
        schedule.setEndDate(request.endDate());
        if (request.timezone() != null) {
            schedule.setTimezone(request.timezone());
        }
        if (request.status() != null) {
            schedule.setStatus(request.status());
        }
        // Tăng version nghiệp vụ mỗi lần cập nhật (để đồng bộ lại xuống thiết bị).
        schedule.setVersion(schedule.getVersion() + 1);
        schedule = scheduleRepository.save(schedule);

        // Cập nhật lại danh sách nhắc nếu client gửi kèm.
        if (request.reminders() != null) {
            reminderRepository.deleteByScheduleId(scheduleId);
            saveReminders(scheduleId, request.reminders());
        }
        medicationSyncService.syncSchedule(scheduleId);
        return toResponse(schedule);
    }

    @Transactional
    public void delete(UUID scheduleId) {
        MedicationSchedule schedule = getEntity(scheduleId);
        medicationSyncService.syncDeletion(scheduleId);
        // reminders/logs/syncs tự xóa theo ON DELETE CASCADE ở DB.
        scheduleRepository.delete(schedule);
    }

    /** Xác nhận uống thuốc từ app. */
    @Transactional
    public MedicationLogResponse confirm(UUID logId, ConfirmMedicationRequest request) {
        MedicationLog log = logRepository.findById(logId)
                .orElseThrow(() -> new NotFoundException("Medication log not found: " + logId));
        log.setStatus("TAKEN");
        log.setConfirmedAt(Instant.now());
        if (request != null && request.note() != null) {
            log.setNote(request.note());
        }
        return MedicationLogResponse.from(logRepository.save(log));
    }

    /** Đánh dấu bỏ qua cữ thuốc từ app. */
    @Transactional
    public MedicationLogResponse skip(UUID logId, ConfirmMedicationRequest request) {
        MedicationLog log = logRepository.findById(logId)
                .orElseThrow(() -> new NotFoundException("Medication log not found: " + logId));
        log.setStatus("SKIPPED");
        log.setConfirmedAt(Instant.now());
        if (request != null && request.note() != null) {
            log.setNote(request.note());
        }
        return MedicationLogResponse.from(logRepository.save(log));
    }

    @Transactional(readOnly = true)
    public List<MedicationLogResponse> listLogsBySchedule(UUID scheduleId) {
        getEntity(scheduleId);
        return logRepository.findByScheduleIdOrderByScheduledAtDesc(scheduleId).stream()
                .map(MedicationLogResponse::from)
                .toList();
    }

    @Transactional(readOnly = true)
    public List<MedicationLogResponse> listLogsByElderly(UUID elderlyId, String status) {
        elderlyProfileRepository.findById(elderlyId)
                .orElseThrow(() -> new NotFoundException("Elderly profile not found: " + elderlyId));
        List<UUID> scheduleIds = scheduleRepository.findByElderlyIdOrderByCreatedAtDesc(elderlyId).stream()
                .map(MedicationSchedule::getId)
                .toList();
        if (scheduleIds.isEmpty()) {
            return List.of();
        }
        List<MedicationLog> logs = (status != null && !status.isBlank())
                ? logRepository.findByScheduleIdInAndStatusOrderByScheduledAtDesc(scheduleIds, status.trim().toUpperCase())
                : logRepository.findByScheduleIdInOrderByScheduledAtDesc(scheduleIds);
        return logs.stream().map(MedicationLogResponse::from).toList();
    }

    /**
     * Xử lý webhook xác nhận từ ThingsBoard. Idempotent theo (scheduleId, scheduledAt).
     * Tìm log theo khóa đó: nếu có thì cập nhật, chưa có thì tạo mới.
     */
    @Transactional
    public MedicationLogResponse handleConfirmation(ThingsBoardConfirmationRequest request) {
        if (request.scheduleId() == null) {
            throw new IllegalArgumentException("scheduleId is required");
        }
        Instant scheduledAt = request.scheduledAt() != null
                ? request.scheduledAt()
                : (request.confirmedAt() != null ? request.confirmedAt() : Instant.now());
        String status = resolveStatus(request.result());

        MedicationLog log = logRepository.findByScheduleIdAndScheduledAt(request.scheduleId(), scheduledAt)
                .orElseGet(() -> MedicationLog.builder()
                        .scheduleId(request.scheduleId())
                        .scheduledAt(scheduledAt)
                        .status(status)
                        .build());
        log.setStatus(status);
        log.setConfirmedAt(request.confirmedAt() != null ? request.confirmedAt() : Instant.now());
        if (request.deviceId() != null) {
            log.setSourceDeviceId(request.deviceId());
        }
        return MedicationLogResponse.from(logRepository.save(log));
    }

    @Transactional(readOnly = true)
    public MedicationSchedule getEntity(UUID scheduleId) {
        return scheduleRepository.findById(scheduleId)
                .orElseThrow(() -> new NotFoundException("Medication schedule not found: " + scheduleId));
    }

    private String resolveStatus(String result) {
        if (result == null) {
            return "SKIPPED";
        }
        return switch (result.trim().toUpperCase()) {
            case "TAKEN" -> "TAKEN";
            case "MISSED" -> "MISSED";
            case "SKIPPED" -> "SKIPPED";
            default -> "SKIPPED";
        };
    }

    private void saveReminders(UUID scheduleId, List<ReminderRequest> reminders) {
        if (reminders == null) {
            return;
        }
        for (ReminderRequest reminder : reminders) {
            reminderRepository.save(MedicationReminder.builder()
                    .scheduleId(scheduleId)
                    .reminderTime(parseTime(reminder.time()))
                    .repeatRule(reminder.repeatRule() != null ? reminder.repeatRule() : DEFAULT_REPEAT_RULE)
                    .enabled(reminder.enabled() != null ? reminder.enabled() : Boolean.TRUE)
                    .build());
        }
    }

    private LocalTime parseTime(String time) {
        try {
            return LocalTime.parse(time.trim());
        } catch (Exception ex) {
            throw new IllegalArgumentException("Invalid reminder time (expected HH:mm): " + time);
        }
    }

    private MedicationScheduleResponse toResponse(MedicationSchedule schedule) {
        List<ReminderResponse> reminders = reminderRepository.findByScheduleId(schedule.getId()).stream()
                .map(ReminderResponse::from)
                .toList();
        return MedicationScheduleResponse.from(schedule, reminders);
    }
}
