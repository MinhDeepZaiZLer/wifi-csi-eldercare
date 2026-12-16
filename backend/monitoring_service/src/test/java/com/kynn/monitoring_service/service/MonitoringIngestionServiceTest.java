package com.kynn.monitoring_service.service;

import com.kynn.monitoring_service.dto.request.ThingsBoardTelemetryRequest;
import com.kynn.monitoring_service.entity.ActivityEvent;
import com.kynn.monitoring_service.entity.DeviceLatestState;
import com.kynn.monitoring_service.integration.DeviceServiceClient;
import com.kynn.monitoring_service.integration.EventServiceClient;
import com.kynn.monitoring_service.repository.ActivityEventRepository;
import com.kynn.monitoring_service.repository.DeviceLatestStateRepository;
import com.kynn.monitoring_service.repository.DeviceStatusHistoryRepository;
import com.kynn.monitoring_service.repository.IntegrationMessageRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.argThat;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class MonitoringIngestionServiceTest {

    @Mock
    private DeviceLatestStateRepository latestStateRepository;
    @Mock
    private ActivityEventRepository activityEventRepository;
    @Mock
    private DeviceStatusHistoryRepository statusHistoryRepository;
    @Mock
    private IntegrationMessageRepository integrationMessageRepository;
    @Mock
    private DeviceServiceClient deviceServiceClient;
    @Mock
    private EventServiceClient eventServiceClient;
    @Mock
    private MonitoringRealtimeService realtimeService;

    @InjectMocks
    private MonitoringIngestionService ingestionService;

    @Test
    void heartbeatRestoresOnlineAfterOfflineAndWritesStatusHistory() {
        UUID thingsboardId = UUID.randomUUID();
        UUID deviceId = UUID.randomUUID();
        Instant occurredAt = Instant.now();
        DeviceLatestState state = DeviceLatestState.builder()
                .deviceId(deviceId)
                .onlineStatus("OFFLINE")
                .build();

        when(integrationMessageRepository.findByMessageId("heartbeat-1")).thenReturn(Optional.empty());
        when(deviceServiceClient.getByThingsboardId(thingsboardId)).thenReturn(
                new DeviceServiceClient.DeviceDto(deviceId, "CSI-01", thingsboardId, "CSI", "CSI", "ACTIVE"));
        when(latestStateRepository.findById(deviceId)).thenReturn(Optional.of(state));

        var result = ingestionService.ingestTelemetry(new ThingsBoardTelemetryRequest(
                "heartbeat-1", thingsboardId, null, "HEARTBEAT", null, occurredAt));

        assertEquals("PROCESSED", result.status());
        assertEquals("ONLINE", state.getOnlineStatus());
        assertEquals(occurredAt, state.getLastHeartbeatAt());
        assertEquals(occurredAt, state.getLastSeenAt());
        verify(statusHistoryRepository).save(argThat(history ->
                deviceId.equals(history.getDeviceId())
                        && "ONLINE".equals(history.getStatus())
                        && "heartbeat-1".equals(history.getMessageId())));
        verify(realtimeService).publishAfterCommit(deviceId, "HEARTBEAT", "heartbeat-1");
    }

    @Test
    void normalActivityIsStoredAndKeepsDeviceOnline() {
        UUID thingsboardId = UUID.randomUUID();
        UUID deviceId = UUID.randomUUID();
        Instant occurredAt = Instant.now();
        DeviceLatestState state = DeviceLatestState.builder()
                .deviceId(deviceId)
                .onlineStatus("OFFLINE")
                .build();

        when(integrationMessageRepository.findByMessageId("activity-normal-1")).thenReturn(Optional.empty());
        when(deviceServiceClient.getByThingsboardId(thingsboardId)).thenReturn(
                new DeviceServiceClient.DeviceDto(deviceId, "CSI-01", thingsboardId, "CSI", "CSI", "ACTIVE"));
        when(latestStateRepository.findById(deviceId)).thenReturn(Optional.of(state));

        var result = ingestionService.ingestTelemetry(new ThingsBoardTelemetryRequest(
                "activity-normal-1", thingsboardId, null, "ACTIVITY_UPDATE", "NORMAL", occurredAt));

        assertEquals("PROCESSED", result.status());
        assertEquals("NORMAL", state.getActivity());
        assertEquals("ONLINE", state.getOnlineStatus());
        verify(activityEventRepository).save(argThat((ActivityEvent event) ->
                deviceId.equals(event.getDeviceId())
                        && "NORMAL".equals(event.getActivity())
                        && "activity-normal-1".equals(event.getMessageId())));
    }

    @Test
    void activityResolvesByHardwareIdWhenThingsboardIdIsUnavailable() {
        UUID deviceId = UUID.randomUUID();
        Instant occurredAt = Instant.now();
        String hardwareId = "csi-node-room-01";

        when(integrationMessageRepository.findByMessageId("activity-hardware-id-1")).thenReturn(Optional.empty());
        when(deviceServiceClient.getByHardwareId(hardwareId)).thenReturn(
                new DeviceServiceClient.DeviceDto(deviceId, hardwareId, UUID.randomUUID(), "CSI", "CSI", "ACTIVE"));

        var result = ingestionService.ingestTelemetry(new ThingsBoardTelemetryRequest(
                "activity-hardware-id-1", null, hardwareId, "ACTIVITY_UPDATE", "WALKING", occurredAt));

        assertEquals("PROCESSED", result.status());
        assertEquals(deviceId, result.deviceId());
        verify(latestStateRepository).save(argThat(state ->
                deviceId.equals(state.getDeviceId())
                        && "WALKING".equals(state.getActivity())
                        && "ONLINE".equals(state.getOnlineStatus())));
        verify(deviceServiceClient).getByHardwareId(hardwareId);
    }
}
