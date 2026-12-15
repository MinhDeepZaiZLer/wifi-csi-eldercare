package com.kynn.care_service.repository;

import com.kynn.care_service.entity.MedicationDeviceSync;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface MedicationDeviceSyncRepository extends JpaRepository<MedicationDeviceSync, UUID> {

    List<MedicationDeviceSync> findByScheduleId(UUID scheduleId);

    Optional<MedicationDeviceSync> findByScheduleIdAndDeviceIdAndVersion(UUID scheduleId, UUID deviceId, Integer version);
}
