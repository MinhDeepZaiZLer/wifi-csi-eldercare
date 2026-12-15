package com.kynn.monitoring_service.repository;

import com.kynn.monitoring_service.entity.DeviceStatusHistory;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.UUID;

public interface DeviceStatusHistoryRepository extends JpaRepository<DeviceStatusHistory, UUID> {
    Page<DeviceStatusHistory> findByDeviceIdOrderByOccurredAtDesc(UUID deviceId, Pageable pageable);
}
