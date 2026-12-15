package com.kynn.device_service.service;

import com.kynn.device_service.dto.CreateDeviceRequest;
import com.kynn.device_service.dto.DeviceResponse;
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
                new CreateDeviceRequest("ESP32-001", null, "Bedroom Sensor", "ESP32_CSI"));
        assertEquals(roomId, created.currentRoomId());

        Device owned = new Device();
        owned.setId(deviceId);
        owned.setHardwareId("ESP32-001");
        owned.setDeviceName("Bedroom Sensor");
        owned.setOwnerUserId(userA);
        when(deviceRepository.findByOwnerUserId(userA)).thenReturn(List.of(owned));

        List<DeviceResponse> list = deviceService.listDevices(null);
        assertEquals(1, list.size());
        assertEquals(deviceId, list.getFirst().id());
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
