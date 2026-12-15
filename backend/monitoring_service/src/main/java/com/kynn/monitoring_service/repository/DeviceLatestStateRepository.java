package com.kynn.monitoring_service.repository;

import com.kynn.monitoring_service.entity.DeviceLatestState;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface DeviceLatestStateRepository extends JpaRepository<DeviceLatestState, UUID> {
    List<DeviceLatestState> findByDeviceIdIn(List<UUID> deviceIds);
}
