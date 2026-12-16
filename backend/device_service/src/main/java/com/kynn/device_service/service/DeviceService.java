package com.kynn.device_service.service;

import com.kynn.device_service.common.UserContext;
import com.kynn.device_service.dto.CreateDeviceRequest;
import com.kynn.device_service.dto.DeviceAssignmentResponse;
import com.kynn.device_service.dto.DeviceResponse;
import com.kynn.device_service.dto.ProvisionResponse;
import com.kynn.device_service.dto.RoomDeviceResponse;
import com.kynn.device_service.dto.UpdateDeviceRequest;
import com.kynn.device_service.entity.Device;
import com.kynn.device_service.entity.DeviceCategory;
import com.kynn.device_service.entity.DeviceRoomAssignment;
import com.kynn.device_service.exception.ConflictException;
import com.kynn.device_service.exception.ResourceNotFoundException;
import com.kynn.device_service.integration.TbCredentials;
import com.kynn.device_service.integration.TbDevice;
import com.kynn.device_service.integration.ThingsBoardClient;
import com.kynn.device_service.repository.DeviceRepository;
import com.kynn.device_service.repository.DeviceRoomAssignmentRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Service
public class DeviceService {

    private static final Logger log = LoggerFactory.getLogger(DeviceService.class);

    private final DeviceRepository deviceRepository;
    private final DeviceRoomAssignmentRepository assignmentRepository;
    private final ThingsBoardClient thingsBoardClient;

    public DeviceService(DeviceRepository deviceRepository,
                         DeviceRoomAssignmentRepository assignmentRepository,
                         ThingsBoardClient thingsBoardClient) {
        this.deviceRepository = deviceRepository;
        this.assignmentRepository = assignmentRepository;
        this.thingsBoardClient = thingsBoardClient;
    }

    // ----- Thiet bi -----

    @Transactional
    public DeviceResponse createDevice(CreateDeviceRequest request) {
        String hardwareId = request.hardwareId().trim();
        if (deviceRepository.existsByHardwareId(hardwareId)) {
            throw new ConflictException("hardwareId da ton tai: " + hardwareId);
        }
        if (request.thingsboardDeviceId() != null
                && deviceRepository.existsByThingsboardDeviceId(request.thingsboardDeviceId())) {
            throw new ConflictException("thingsboardDeviceId da ton tai: " + request.thingsboardDeviceId());
        }

        Device device = new Device();
        device.setHardwareId(hardwareId);
        device.setThingsboardDeviceId(request.thingsboardDeviceId());
        device.setDeviceName(request.deviceName().trim());
        device.setOwnerUserId(UserContext.getCurrentUserId().orElse(null));
        if (request.deviceType() != null && !request.deviceType().isBlank()) {
            device.setDeviceType(request.deviceType().trim());
        }
        if (request.deviceCategory() != null) {
            device.setDeviceCategory(request.deviceCategory());
        }
        device.setStatus("ACTIVE");

        Device saved = deviceRepository.save(device);
        syncDeviceCategoryAttribute(saved);
        return toDeviceResponse(saved);
    }

    @Transactional(readOnly = true)
    public List<DeviceResponse> listDevices(String status, DeviceCategory deviceCategory) {
        UUID currentUserId = UserContext.getCurrentUserId().orElse(null);
        boolean hasStatus = status != null && !status.isBlank();
        String normalizedStatus = hasStatus ? status.trim() : null;
        List<Device> devices;
        if (currentUserId != null) {
            if (deviceCategory != null && hasStatus) {
                devices = deviceRepository.findByOwnerUserIdAndStatusAndDeviceCategory(
                        currentUserId, normalizedStatus, deviceCategory);
            } else if (deviceCategory != null) {
                devices = deviceRepository.findByOwnerUserIdAndDeviceCategory(currentUserId, deviceCategory);
            } else if (hasStatus) {
                devices = deviceRepository.findByOwnerUserIdAndStatus(currentUserId, normalizedStatus);
            } else {
                devices = deviceRepository.findByOwnerUserId(currentUserId);
            }
        } else {
            if (deviceCategory != null && hasStatus) {
                devices = deviceRepository.findByStatusAndDeviceCategory(normalizedStatus, deviceCategory);
            } else if (deviceCategory != null) {
                devices = deviceRepository.findByDeviceCategory(deviceCategory);
            } else if (hasStatus) {
                devices = deviceRepository.findByStatus(normalizedStatus);
            } else {
                devices = deviceRepository.findAll();
            }
        }
        return devices.stream().map(this::toDeviceResponse).toList();
    }

    @Transactional(readOnly = true)
    public DeviceResponse getDevice(UUID id) {
        return toDeviceResponse(requireDevice(id));
    }

    @Transactional
    public DeviceResponse updateDevice(UUID id, UpdateDeviceRequest request) {
        Device device = requireDevice(id);

        if (request.hardwareId() != null && !request.hardwareId().isBlank()) {
            String newHardwareId = request.hardwareId().trim();
            if (!newHardwareId.equals(device.getHardwareId()) && deviceRepository.existsByHardwareId(newHardwareId)) {
                throw new ConflictException("hardwareId da ton tai: " + newHardwareId);
            }
            device.setHardwareId(newHardwareId);
        }
        if (request.thingsboardDeviceId() != null
                && !request.thingsboardDeviceId().equals(device.getThingsboardDeviceId())) {
            if (deviceRepository.existsByThingsboardDeviceId(request.thingsboardDeviceId())) {
                throw new ConflictException("thingsboardDeviceId da ton tai: " + request.thingsboardDeviceId());
            }
            device.setThingsboardDeviceId(request.thingsboardDeviceId());
        }
        if (request.deviceName() != null && !request.deviceName().isBlank()) {
            device.setDeviceName(request.deviceName().trim());
        }
        if (request.deviceType() != null && !request.deviceType().isBlank()) {
            device.setDeviceType(request.deviceType().trim());
        }
        if (request.status() != null && !request.status().isBlank()) {
            device.setStatus(request.status().trim());
        }

        return toDeviceResponse(deviceRepository.save(device));
    }

    @Transactional
    public void deleteDevice(UUID id) {
        Device device = requireDevice(id);
        deviceRepository.delete(device);
    }

    @Transactional(readOnly = true)
    public DeviceResponse getDeviceByThingsboardId(UUID thingsboardDeviceId) {
        Device device = deviceRepository.findByThingsboardDeviceId(thingsboardDeviceId)
                .orElseThrow(() -> new ResourceNotFoundException(
                        "Khong tim thay thiet bi voi thingsboardDeviceId: " + thingsboardDeviceId));
        return toDeviceResponse(device);
    }

    @Transactional(readOnly = true)
    public DeviceResponse getDeviceByHardwareId(String hardwareId) {
        Device device = deviceRepository.findByHardwareId(hardwareId.trim())
                .orElseThrow(() -> new ResourceNotFoundException(
                        "Khong tim thay thiet bi voi hardwareId: " + hardwareId));
        return toDeviceResponse(device);
    }

    // ----- Gan phong -----

    @Transactional
    public DeviceAssignmentResponse assignRoom(UUID deviceId, UUID roomId) {
        Device device = requireDevice(deviceId);
        if (device.getOwnerUserId() == null) {
            UserContext.getCurrentUserId().ifPresent(uid -> {
                device.setOwnerUserId(uid);
                deviceRepository.save(device);
            });
        }

        DeviceRoomAssignment active = assignmentRepository
                .findByDeviceIdAndUnassignedAtIsNull(deviceId)
                .orElse(null);

        if (active != null) {
            // Neu dang o dung phong nay thi bao trung, khong tao assignment moi.
            if (active.getRoomId().equals(roomId)) {
                throw new ConflictException("Thiet bi " + deviceId + " da duoc gan vao phong " + roomId);
            }
            // Dong assignment cu truoc khi tao assignment moi.
            active.setUnassignedAt(Instant.now());
            assignmentRepository.save(active);
        }

        DeviceRoomAssignment assignment = new DeviceRoomAssignment();
        assignment.setDeviceId(device.getId());
        assignment.setRoomId(roomId);
        assignment.setAssignedAt(Instant.now());

        return toAssignmentResponse(assignmentRepository.save(assignment));
    }

    @Transactional
    public DeviceAssignmentResponse unassign(UUID deviceId) {
        requireDevice(deviceId);

        DeviceRoomAssignment active = assignmentRepository
                .findByDeviceIdAndUnassignedAtIsNull(deviceId)
                .orElseThrow(() -> new ResourceNotFoundException(
                        "Thiet bi " + deviceId + " hien khong duoc gan vao phong nao"));

        active.setUnassignedAt(Instant.now());
        return toAssignmentResponse(assignmentRepository.save(active));
    }

    @Transactional(readOnly = true)
    public List<DeviceAssignmentResponse> getAssignments(UUID deviceId) {
        requireDevice(deviceId);
        return assignmentRepository.findByDeviceIdOrderByAssignedAtDesc(deviceId).stream()
                .map(this::toAssignmentResponse)
                .toList();
    }

    @Transactional(readOnly = true)
    public List<RoomDeviceResponse> getRoomDevices(UUID roomId) {
        List<UUID> deviceIds = assignmentRepository.findByRoomIdAndUnassignedAtIsNull(roomId).stream()
                .map(DeviceRoomAssignment::getDeviceId)
                .toList();
        if (deviceIds.isEmpty()) {
            return List.of();
        }
        return deviceRepository.findAllById(deviceIds).stream()
                .map(this::toRoomDeviceResponse)
                .toList();
    }

    @Transactional(readOnly = true)
    public DeviceAssignmentResponse getCurrentAssignment(UUID deviceId) {
        return assignmentRepository.findByDeviceIdAndUnassignedAtIsNull(deviceId)
                .map(this::toAssignmentResponse)
                .orElseThrow(() -> new ResourceNotFoundException("Thiet bi chua duoc gan vao phong nao: " + deviceId));
    }

    // ----- ThingsBoard provisioning -----

    @Transactional
    public ProvisionResponse provisionThingsBoard(UUID deviceId) {
        Device device = requireDevice(deviceId);

        var created = thingsBoardClient.createDevice(device.getDeviceName(), device.getDeviceType());
        if (created.isEmpty()) {
            // Xu ly mem: ThingsBoard khong kha dung, khong lam sap service.
            log.warn("Provision ThingsBoard that bai cho thiet bi {}", deviceId);
            return new ProvisionResponse(false, null, null, null, null,
                    "Khong the provision len ThingsBoard (khong kha dung hoac loi xac thuc)");
        }

        TbDevice tbDevice = created.get();
        device.setThingsboardDeviceId(tbDevice.id());
        deviceRepository.save(device);
        syncDeviceCategoryAttribute(device);

        TbCredentials credentials = thingsBoardClient.getDeviceCredentials(tbDevice.id()).orElse(null);

        return new ProvisionResponse(
                true,
                tbDevice.id(),
                credentials != null ? credentials.credentialsId() : null,
                credentials != null ? credentials.credentialsType() : null,
                credentials != null ? credentials.credentialsValue() : null,
                "Provision thanh cong"
        );
    }

    // ----- Helper -----

    private Device requireDevice(UUID id) {
        Device device = deviceRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Khong tim thay thiet bi voi id: " + id));
        UUID currentUserId = UserContext.getCurrentUserId().orElse(null);
        if (currentUserId != null && device.getOwnerUserId() != null && !device.getOwnerUserId().equals(currentUserId)) {
            throw new ResourceNotFoundException("Khong tim thay thiet bi voi id: " + id);
        }
        return device;
    }

    private DeviceResponse toDeviceResponse(Device device) {
        UUID currentRoomId = assignmentRepository.findByDeviceIdAndUnassignedAtIsNull(device.getId())
                .map(DeviceRoomAssignment::getRoomId)
                .orElse(null);
        return new DeviceResponse(
                device.getId(),
                device.getHardwareId(),
                device.getThingsboardDeviceId(),
                device.getDeviceName(),
                device.getDeviceType(),
                device.getDeviceCategory(),
                getOnlineStatus(device),
                device.getStatus(),
                currentRoomId,
                device.getLastConnectedAt(),
                device.getCreatedAt(),
                device.getUpdatedAt()
        );
    }

    private String getOnlineStatus(Device device) {
        if (device.getDeviceCategory() != DeviceCategory.REMINDER) {
            return null;
        }
        UUID thingsboardDeviceId = device.getThingsboardDeviceId();
        if (thingsboardDeviceId == null) {
            return "UNKNOWN";
        }
        return thingsBoardClient.getDeviceActive(thingsboardDeviceId)
                .map(active -> active ? "ONLINE" : "OFFLINE")
                .orElse("UNKNOWN");
    }

    private RoomDeviceResponse toRoomDeviceResponse(Device device) {
        return new RoomDeviceResponse(
                device.getId(),
                device.getHardwareId(),
                device.getThingsboardDeviceId(),
                device.getDeviceName(),
                device.getDeviceType(),
                device.getDeviceCategory(),
                device.getStatus()
        );
    }

    private void syncDeviceCategoryAttribute(Device device) {
        UUID thingsboardDeviceId = device.getThingsboardDeviceId();
        if (thingsboardDeviceId == null) {
            return;
        }
        String category = device.getDeviceCategory().name();
        String role = device.getDeviceCategory() == DeviceCategory.REMINDER
                ? "medication-reminder"
                : "wifi-csi";
        if (!thingsBoardClient.saveDeviceAttributes(
                thingsboardDeviceId,
                "SERVER_SCOPE",
                Map.of("deviceCategory", category, "deviceRole", role))) {
            log.warn("Không đồng bộ được phân loại {} lên ThingsBoard cho thiết bị {}",
                    category, device.getId());
        }
    }

    private DeviceAssignmentResponse toAssignmentResponse(DeviceRoomAssignment assignment) {
        return new DeviceAssignmentResponse(
                assignment.getId(),
                assignment.getDeviceId(),
                assignment.getRoomId(),
                assignment.getAssignedAt(),
                assignment.getUnassignedAt(),
                assignment.isActive()
        );
    }
}
