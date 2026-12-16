package com.kynn.device_service.repository;

import com.kynn.device_service.entity.Device;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface DeviceRepository extends JpaRepository<Device, UUID> {

    boolean existsByHardwareId(String hardwareId);

    Optional<Device> findByHardwareId(String hardwareId);

    boolean existsByThingsboardDeviceId(UUID thingsboardDeviceId);

    Optional<Device> findByThingsboardDeviceId(UUID thingsboardDeviceId);

    List<Device> findByStatus(String status);

    List<Device> findByOwnerUserId(UUID ownerUserId);

    List<Device> findByOwnerUserIdAndStatus(UUID ownerUserId, String status);
}
