package com.kynn.device_service.repository;

import com.kynn.device_service.entity.Device;
import com.kynn.device_service.entity.DeviceCategory;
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

    List<Device> findByDeviceCategory(DeviceCategory deviceCategory);

    List<Device> findByStatusAndDeviceCategory(String status, DeviceCategory deviceCategory);

    List<Device> findByOwnerUserIdAndDeviceCategory(UUID ownerUserId, DeviceCategory deviceCategory);

    List<Device> findByOwnerUserIdAndStatusAndDeviceCategory(
            UUID ownerUserId, String status, DeviceCategory deviceCategory);
}
