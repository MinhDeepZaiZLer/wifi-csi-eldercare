package com.kynn.monitoring_service.service;

import com.kynn.monitoring_service.dto.response.DeviceStateResponse;
import com.kynn.monitoring_service.entity.ActivityEvent;
import com.kynn.monitoring_service.entity.DeviceLatestState;
import com.kynn.monitoring_service.integration.CareServiceClient;
import com.kynn.monitoring_service.integration.DeviceServiceClient;
import com.kynn.monitoring_service.repository.ActivityEventRepository;
import com.kynn.monitoring_service.repository.DeviceLatestStateRepository;
import com.kynn.monitoring_service.repository.DeviceStatusHistoryRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class MonitoringQueryServiceTest {

    @Mock
    private DeviceLatestStateRepository latestStateRepository;
    @Mock
    private ActivityEventRepository activityEventRepository;
    @Mock
    private DeviceStatusHistoryRepository statusHistoryRepository;
    @Mock
    private CareServiceClient careServiceClient;
    @Mock
    private DeviceServiceClient deviceServiceClient;

    @InjectMocks
    private MonitoringQueryService queryService;

    @Test
    void getElderlyDeviceStates_returnsEmptyWhenNoRooms() {
        UUID elderlyId = UUID.randomUUID();
        when(careServiceClient.getElderlyContext(elderlyId)).thenReturn(null);

        List<DeviceStateResponse> result = queryService.getElderlyDeviceStates(elderlyId);
        assertTrue(result.isEmpty());
    }

    @Test
    void getElderlyDeviceStates_resolvesRoomDevicesAndMapsStates() {
        UUID elderlyId = UUID.randomUUID();
        UUID roomId = UUID.randomUUID();
        UUID deviceId = UUID.randomUUID();

        when(careServiceClient.getElderlyContext(elderlyId)).thenReturn(
                new CareServiceClient.ElderlyContextDto(
                        null, null, List.of(new CareServiceClient.RoomDto(roomId, UUID.randomUUID(), "Bedroom"))));
        when(deviceServiceClient.getDevicesByRoom(roomId)).thenReturn(
                List.of(new DeviceServiceClient.DeviceDto(deviceId, "ESP32-01", null, "Sensor", "ESP32_CSI", "ACTIVE")));

        DeviceLatestState state = DeviceLatestState.builder()
                .deviceId(deviceId)
                .activity("WALKING")
                .onlineStatus("ONLINE")
                .build();
        when(latestStateRepository.findByDeviceIdIn(List.of(deviceId))).thenReturn(List.of(state));

        List<DeviceStateResponse> result = queryService.getElderlyDeviceStates(elderlyId);
        assertEquals(1, result.size());
        assertEquals("WALKING", result.getFirst().activity());
        assertEquals("ONLINE", result.getFirst().onlineStatus());
    }

    @Test
    void getElderlyDeviceStates_returnsOfflineForAssignedDeviceWithoutTelemetry() {
        UUID elderlyId = UUID.randomUUID();
        UUID roomId = UUID.randomUUID();
        UUID deviceId = UUID.randomUUID();

        when(careServiceClient.getElderlyContext(elderlyId)).thenReturn(
                new CareServiceClient.ElderlyContextDto(
                        null, null, List.of(new CareServiceClient.RoomDto(roomId, UUID.randomUUID(), "Bedroom"))));
        when(deviceServiceClient.getDevicesByRoom(roomId)).thenReturn(
                List.of(new DeviceServiceClient.DeviceDto(deviceId, "ESP32-02", null, "Sensor", "ESP32_CSI", "ACTIVE")));
        when(latestStateRepository.findByDeviceIdIn(List.of(deviceId))).thenReturn(List.of());

        List<DeviceStateResponse> result = queryService.getElderlyDeviceStates(elderlyId);

        assertEquals(1, result.size());
        assertEquals(deviceId, result.getFirst().deviceId());
        assertEquals("OFFLINE", result.getFirst().onlineStatus());
    }

    @Test
    void getElderlyDeviceStates_excludesReminderDevicesFromMonitoring() {
        UUID elderlyId = UUID.randomUUID();
        UUID roomId = UUID.randomUUID();
        UUID csiDeviceId = UUID.randomUUID();
        UUID reminderDeviceId = UUID.randomUUID();

        when(careServiceClient.getElderlyContext(elderlyId)).thenReturn(
                new CareServiceClient.ElderlyContextDto(
                        null, null, List.of(new CareServiceClient.RoomDto(roomId, UUID.randomUUID(), "Bedroom"))));
        when(deviceServiceClient.getDevicesByRoom(roomId)).thenReturn(List.of(
                new DeviceServiceClient.DeviceDto(
                        csiDeviceId, "ESP32-CSI", null, "Sensor", "ESP32_CSI", "ACTIVE", "CSI"),
                new DeviceServiceClient.DeviceDto(
                        reminderDeviceId, "ESP32-MED", null, "Reminder", "ESP32_REMINDER", "ACTIVE", "REMINDER")));
        when(latestStateRepository.findByDeviceIdIn(List.of(csiDeviceId))).thenReturn(List.of());

        List<DeviceStateResponse> result = queryService.getElderlyDeviceStates(elderlyId);

        assertEquals(1, result.size());
        assertEquals(csiDeviceId, result.getFirst().deviceId());
        assertEquals("OFFLINE", result.getFirst().onlineStatus());
        verify(latestStateRepository).findByDeviceIdIn(List.of(csiDeviceId));
    }

    @Test
    void getElderlyActivities_combinesActivityAndDateFilters() {
        UUID elderlyId = UUID.randomUUID();
        UUID roomId = UUID.randomUUID();
        UUID deviceId = UUID.randomUUID();
        Instant from = Instant.parse("2026-12-15T17:00:00Z");
        Instant to = Instant.parse("2026-12-16T16:59:59.999999Z");
        PageRequest pageable = PageRequest.of(0, 500);

        when(careServiceClient.getElderlyContext(elderlyId)).thenReturn(
                new CareServiceClient.ElderlyContextDto(
                        null, null, List.of(new CareServiceClient.RoomDto(roomId, UUID.randomUUID(), "Bedroom"))));
        when(deviceServiceClient.getDevicesByRoom(roomId)).thenReturn(
                List.of(new DeviceServiceClient.DeviceDto(deviceId, "ESP32-03", null, "Sensor", "ESP32_CSI", "ACTIVE")));
        when(activityEventRepository
                .findByDeviceIdInAndActivityAndOccurredAtBetweenOrderByOccurredAtDesc(
                        List.of(deviceId), "NORMAL", from, to, pageable))
                .thenReturn(new PageImpl<ActivityEvent>(List.of(), pageable, 0));

        var result = queryService.getElderlyActivities(elderlyId, "normal", from, to, 0, 500);

        assertTrue(result.isEmpty());
        verify(activityEventRepository)
                .findByDeviceIdInAndActivityAndOccurredAtBetweenOrderByOccurredAtDesc(
                        List.of(deviceId), "NORMAL", from, to, pageable);
    }
}
