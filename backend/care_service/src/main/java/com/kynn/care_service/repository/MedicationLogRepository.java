package com.kynn.care_service.repository;

import com.kynn.care_service.entity.MedicationLog;
import org.springframework.data.jpa.repository.JpaRepository;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface MedicationLogRepository extends JpaRepository<MedicationLog, UUID> {

    List<MedicationLog> findByScheduleId(UUID scheduleId);

    Optional<MedicationLog> findByScheduleIdAndScheduledAt(UUID scheduleId, Instant scheduledAt);

    List<MedicationLog> findByStatusAndScheduledAtBefore(String status, Instant cutoff);

    List<MedicationLog> findByScheduleIdOrderByScheduledAtDesc(UUID scheduleId);

    List<MedicationLog> findByScheduleIdInOrderByScheduledAtDesc(List<UUID> scheduleIds);

    List<MedicationLog> findByScheduleIdInAndStatusOrderByScheduledAtDesc(List<UUID> scheduleIds, String status);
}
