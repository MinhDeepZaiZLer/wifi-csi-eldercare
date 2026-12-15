package com.kynn.care_service.repository;

import com.kynn.care_service.entity.MedicationSchedule;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface MedicationScheduleRepository extends JpaRepository<MedicationSchedule, UUID> {

    List<MedicationSchedule> findByElderlyIdOrderByCreatedAtDesc(UUID elderlyId);

    List<MedicationSchedule> findByElderlyIdAndStatus(UUID elderlyId, String status);

    List<MedicationSchedule> findByStatus(String status);
}
