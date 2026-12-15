package com.kynn.care_service.repository;

import com.kynn.care_service.entity.MedicationReminder;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.UUID;

public interface MedicationReminderRepository extends JpaRepository<MedicationReminder, UUID> {

    List<MedicationReminder> findByScheduleId(UUID scheduleId);

    @Transactional
    void deleteByScheduleId(UUID scheduleId);
}
