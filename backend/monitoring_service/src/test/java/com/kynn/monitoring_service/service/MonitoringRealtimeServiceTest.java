package com.kynn.monitoring_service.service;

import com.kynn.monitoring_service.entity.DeviceLatestState;
import com.kynn.monitoring_service.integration.CareServiceClient;
import com.kynn.monitoring_service.integration.DeviceServiceClient;
import com.kynn.monitoring_service.repository.DeviceLatestStateRepository;
import com.kynn.monitoring_service.repository.DeviceStatusHistoryRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class MonitoringRealtimeServiceTest {

    @Mock
    private MonitoringRealtimePublisher publisher;
    @Mock
    private MonitoringQueryService queryService;
    @Mock
    private DeviceLatestStateRepository latestStateRepository;
    @Mock
    private DeviceStatusHistoryRepository statusHistoryRepository;
    @Mock
    private CareServiceClient careServiceClient;
    @Mock
    private DeviceServiceClient deviceServiceClient;

    private MonitoringRealtimeService realtimeService;

    @BeforeEach
    void setUp() {
        realtimeService = new MonitoringRealtimeService(
                publisher,
                queryService,
                latestStateRepository,
                statusHistoryRepository,
                careServiceClient,
                deviceServiceClient,
                60,
                true);
    }

    @Test
    void staleOnlineDeviceIsMarkedOfflineAndRecorded() {
        UUID deviceId = UUID.randomUUID();
        DeviceLatestState state = DeviceLatestState.builder()
                .deviceId(deviceId)
                .onlineStatus("ONLINE")
                .lastSeenAt(Instant.now().minusSeconds(120))
                .build();
        when(latestStateRepository.findByOnlineStatusAndLastSeenAtBefore(eq("ONLINE"), any(Instant.class)))
                .thenReturn(List.of(state));

        realtimeService.markStaleDevicesOffline();

        assertEquals("OFFLINE", state.getOnlineStatus());
        verify(latestStateRepository).save(state);
        verify(statusHistoryRepository).save(any());
    }
}
