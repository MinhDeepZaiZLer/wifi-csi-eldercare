package com.kynn.device_service.repository;

import com.kynn.device_service.entity.DeviceRoomAssignment;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface DeviceRoomAssignmentRepository extends JpaRepository<DeviceRoomAssignment, UUID> {

    /** Assignment dang hieu luc (chua unassign) cua mot thiet bi. */
    Optional<DeviceRoomAssignment> findByDeviceIdAndUnassignedAtIsNull(UUID deviceId);

    /** Tat ca assignment dang hieu luc trong mot phong. */
    List<DeviceRoomAssignment> findByRoomIdAndUnassignedAtIsNull(UUID roomId);

    /** Assignment dang hieu luc cua nhieu thiet bi (dung de map sang thong tin phong). */
    List<DeviceRoomAssignment> findByDeviceIdInAndUnassignedAtIsNull(Collection<UUID> deviceIds);

    /** Lich su gan phong cua mot thiet bi, moi nhat truoc. */
    List<DeviceRoomAssignment> findByDeviceIdOrderByAssignedAtDesc(UUID deviceId);
}
