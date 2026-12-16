package com.kynn.device_service.service;

import com.kynn.device_service.dto.CreateDeviceRequest;
import com.kynn.device_service.dto.DeviceResponse;
import com.kynn.device_service.entity.DeviceCategory;
import com.kynn.device_service.entity.Device;
import com.kynn.device_service.entity.DeviceRoomAssignment;
import com.kynn.device_service.exception.ResourceNotFoundException;
import com.kynn.device_service.integration.ThingsBoardClient;
import com.kynn.device_service.repository.DeviceRepository;
import com.kynn.device_service.repository.DeviceRoomAssignmentRepository;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class DeviceServiceTest {

    @Mock
    private DeviceRepository deviceRepository;
    @Mock
    private DeviceRoomAssignmentRepository assignmentRepository;
    @Mock
    private ThingsBoardClient thingsBoardClient;

    @InjectMocks
    private DeviceService deviceService;

    @AfterEach
    void clearRequestContext() {
        RequestContextHolder.resetRequestAttributes();
    }

    private void setCurrentUser(UUID userId) {
        MockHttpServletRequest request = new MockHttpServletRequest();
        request.addHeader("X-User-Id", userId.toString());
        RequestContextHolder.setRequestAttributes(new ServletRequestAttributes(request));
    }

    @Test
    void createAndListDevices_scopesByOwnerUserIdAndIncludesCurrentRoomId() {
        UUID userA = UUID.randomUUID();
        UUID deviceId = UUID.randomUUID();
        UUID roomId = UUID.randomUUID();
        setCurrentUser(userA);

        when(deviceRepository.existsByHardwareId("ESP32-001")).thenReturn(false);
        when(deviceRepository.save(any(Device.class))).thenAnswer(inv -> {
            Device d = inv.getArgument(0);
            d.setId(deviceId);
            return d;
        });

        DeviceRoomAssignment assignment = new DeviceRoomAssignment();
        assignment.setDeviceId(deviceId);
        assignment.setRoomId(roomId);
        when(assignmentRepository.findByDeviceIdAndUnassignedAtIsNull(deviceId))
                .thenReturn(Optional.of(assignment));

        DeviceResponse created = deviceService.createDevice(
                new CreateDeviceRequest("ESP32-001", null, "Bedroom Sensor", "ESP32_CSI",
                        DeviceCategory.REMINDER));
        assertEquals(roomId, created.currentRoomId());
        assertEquals(DeviceCategory.REMINDER, created.deviceCategory());
        assertEquals("UNKNOWN", created.onlineStatus());

        Device owned = new Device();
        owned.setId(deviceId);
        owned.setHardwareId("ESP32-001");
        owned.setDeviceName("Bedroom Sensor");
        owned.setOwnerUserId(userA);
        owned.setDeviceCategory(DeviceCategory.REMINDER);
        when(deviceRepository.findByOwnerUserIdAndDeviceCategory(userA, DeviceCategory.REMINDER))
                .thenReturn(List.of(owned));

        List<DeviceResponse> list = deviceService.listDevices(null, DeviceCategory.REMINDER);
        assertEquals(1, list.size());
        assertEquals(deviceId, list.getFirst().id());
        assertEquals(DeviceCategory.REMINDER, list.getFirst().deviceCategory());
    }

    @Test
    void createDevice_defaultsMissingCategoryToCsi() {
        when(deviceRepository.existsByHardwareId("ESP32-002")).thenReturn(false);
        when(deviceRepository.save(any(Device.class))).thenAnswer(inv -> {
            Device device = inv.getArgument(0);
            device.setId(UUID.randomUUID());
            return device;
        });
        when(assignmentRepository.findByDeviceIdAndUnassignedAtIsNull(any()))
                .thenReturn(Optional.empty());

        DeviceResponse created = deviceService.createDevice(
                new CreateDeviceRequest("ESP32-002", null, "Sensor", "ESP32_CSI", null));

        assertEquals(DeviceCategory.CSI, created.deviceCategory());
    }

    @Test
    void getDevice_readsReminderConnectionStatusFromThingsBoard() {
        UUID deviceId = UUID.randomUUID();
        UUID thingsboardDeviceId = UUID.randomUUID();
        Device reminder = new Device();
        reminder.setId(deviceId);
        reminder.setThingsboardDeviceId(thingsboardDeviceId);
        reminder.setDeviceCategory(DeviceCategory.REMINDER);
        when(deviceRepository.findById(deviceId)).thenReturn(Optional.of(reminder));
        when(assignmentRepository.findByDeviceIdAndUnassignedAtIsNull(deviceId))
                .thenReturn(Optional.empty());
        when(thingsBoardClient.getDeviceActive(thingsboardDeviceId)).thenReturn(Optional.of(true));

        DeviceResponse result = deviceService.getDevice(deviceId);

        assertEquals("ONLINE", result.onlineStatus());

        when(thingsBoardClient.getDeviceActive(thingsboardDeviceId)).thenReturn(Optional.of(false));
        assertEquals("OFFLINE", deviceService.getDevice(deviceId).onlineStatus());
    }

    @Test
    void getDevice_rejectsDifferentOwner() {
        UUID userA = UUID.randomUUID();
        UUID userB = UUID.randomUUID();
        UUID deviceId = UUID.randomUUID();

        Device device = new Device();
        device.setId(deviceId);
        device.setOwnerUserId(userA);
        when(deviceRepository.findById(deviceId)).thenReturn(Optional.of(device));

        setCurrentUser(userB);
        assertThrows(ResourceNotFoundException.class, () -> deviceService.getDevice(deviceId));
    }
}
