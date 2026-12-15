package com.kynn.care_service.service;

import com.kynn.care_service.dto.response.MedicationLogResponse;
import com.kynn.care_service.entity.CareRelationship;
import com.kynn.care_service.entity.MedicationLog;
import com.kynn.care_service.entity.MedicationReminder;
import com.kynn.care_service.entity.MedicationSchedule;
import com.kynn.care_service.integration.NotificationServiceClient;
import com.kynn.care_service.repository.CareRelationshipRepository;
import com.kynn.care_service.repository.MedicationLogRepository;
import com.kynn.care_service.repository.MedicationReminderRepository;
import com.kynn.care_service.repository.MedicationScheduleRepository;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/**
 * Bộ lập lịch nhắc uống thuốc qua phần mềm (tạo MedicationLog PENDING và gửi push notification).
 * Hoạt động độc lập không cần phần cứng ESP32.
 */
@Service
public class MedicationSchedulerService {

    private static final String DEFAULT_TIMEZONE = "Asia/Ho_Chi_Minh";

    private final MedicationScheduleRepository scheduleRepository;
    private final MedicationReminderRepository reminderRepository;
    private final MedicationLogRepository logRepository;
    private final CareRelationshipRepository careRelationshipRepository;
    private final NotificationServiceClient notificationServiceClient;
    private final long missedGraceMinutes;

    public MedicationSchedulerService(
            MedicationScheduleRepository scheduleRepository,
            MedicationReminderRepository reminderRepository,
            MedicationLogRepository logRepository,
            CareRelationshipRepository careRelationshipRepository,
            NotificationServiceClient notificationServiceClient,
            @Value("${app.medication.missed-grace-minutes:60}") long missedGraceMinutes) {
        this.scheduleRepository = scheduleRepository;
        this.reminderRepository = reminderRepository;
        this.logRepository = logRepository;
        this.careRelationshipRepository = careRelationshipRepository;
        this.notificationServiceClient = notificationServiceClient;
        this.missedGraceMinutes = missedGraceMinutes;
    }

    @Scheduled(fixedDelayString = "${app.medication.reminder-check-ms:60000}")
    @Transactional
    public void runScheduledCheck() {
        processSchedules(scheduleRepository.findByStatus("ACTIVE"));
        markOverdueLogsAsMissed();
    }

    @Transactional
    public List<MedicationLogResponse> triggerCheckForElderly(UUID elderlyId) {
        List<MedicationLogResponse> created = processSchedules(
                scheduleRepository.findByElderlyIdAndStatus(elderlyId, "ACTIVE"));
        markOverdueLogsAsMissed();
        return created;
    }

    private List<MedicationLogResponse> processSchedules(List<MedicationSchedule> schedules) {
        List<MedicationLogResponse> createdLogs = new ArrayList<>();
        Instant now = Instant.now();
        Instant windowStart = now.minus(missedGraceMinutes, ChronoUnit.MINUTES);

        for (MedicationSchedule schedule : schedules) {
            ZoneId zone = resolveZone(schedule.getTimezone());
            LocalDate today = LocalDate.now(zone);
            if (schedule.getStartDate() != null && today.isBefore(schedule.getStartDate())) {
                continue;
            }
            if (schedule.getEndDate() != null && today.isAfter(schedule.getEndDate())) {
                continue;
            }

            List<MedicationReminder> reminders = reminderRepository.findByScheduleId(schedule.getId());
            for (MedicationReminder reminder : reminders) {
                if (!Boolean.TRUE.equals(reminder.getEnabled())) {
                    continue;
                }
                Instant scheduledAt = ZonedDateTime.of(today, reminder.getReminderTime(), zone)
                        .toInstant()
                        .truncatedTo(ChronoUnit.MINUTES);

                if (scheduledAt.isAfter(now) || scheduledAt.isBefore(windowStart)) {
                    continue;
                }
                if (logRepository.findByScheduleIdAndScheduledAt(schedule.getId(), scheduledAt).isPresent()) {
                    continue;
                }

                MedicationLog saved = logRepository.save(MedicationLog.builder()
                        .scheduleId(schedule.getId())
                        .scheduledAt(scheduledAt)
                        .status("PENDING")
                        .build());
                createdLogs.add(MedicationLogResponse.from(saved));

                notifyCaregivers(
                        schedule.getElderlyId(),
                        saved.getId(),
                        "Nhắc uống thuốc: " + schedule.getMedicineName(),
                        "Đến giờ uống " + schedule.getMedicineName()
                                + (schedule.getDosage() != null ? " (" + schedule.getDosage() + ")" : "")
                                + ". Vui lòng xác nhận trên ứng dụng.",
                        "MEDICATION_REMINDER");
            }
        }
        return createdLogs;
    }

    private void markOverdueLogsAsMissed() {
        Instant cutoff = Instant.now().minus(missedGraceMinutes, ChronoUnit.MINUTES);
        List<MedicationLog> overdueLogs = logRepository.findByStatusAndScheduledAtBefore("PENDING", cutoff);
        for (MedicationLog overdue : overdueLogs) {
            overdue.setStatus("MISSED");
            logRepository.save(overdue);
            scheduleRepository.findById(overdue.getScheduleId()).ifPresent(schedule ->
                    notifyCaregivers(
                            schedule.getElderlyId(),
                            overdue.getId(),
                            "Bỏ lỡ cữ thuốc: " + schedule.getMedicineName(),
                            "Chưa ghi nhận xác nhận uống " + schedule.getMedicineName() + " sau thời gian nhắc.",
                            "MEDICATION_MISSED"));
        }
    }

    private void notifyCaregivers(UUID elderlyId, UUID eventId, String title, String body, String type) {
        List<UUID> caregiverIds = careRelationshipRepository
                .findByElderlyIdAndStatus(elderlyId, "ACTIVE").stream()
                .map(CareRelationship::getUserId)
                .distinct()
                .toList();
        notificationServiceClient.sendNotification(caregiverIds, eventId, title, body, type);
    }

    private ZoneId resolveZone(String tz) {
        try {
            return tz != null && !tz.isBlank() ? ZoneId.of(tz) : ZoneId.of(DEFAULT_TIMEZONE);
        } catch (Exception ex) {
            return ZoneId.of(DEFAULT_TIMEZONE);
        }
    }
}
