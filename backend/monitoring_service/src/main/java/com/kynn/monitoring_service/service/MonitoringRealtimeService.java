package com.kynn.monitoring_service.service;

import com.kynn.monitoring_service.dto.response.DeviceStateResponse;
import com.kynn.monitoring_service.entity.DeviceLatestState;
import com.kynn.monitoring_service.entity.DeviceStatusHistory;
import com.kynn.monitoring_service.integration.CareServiceClient;
import com.kynn.monitoring_service.integration.DeviceServiceClient;
import com.kynn.monitoring_service.repository.DeviceLatestStateRepository;
import com.kynn.monitoring_service.repository.DeviceStatusHistoryRepository;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

@Slf4j
@Service
public class MonitoringRealtimeService {

    private final MonitoringRealtimePublisher publisher;
    private final MonitoringQueryService queryService;
    private final DeviceLatestStateRepository latestStateRepository;
    private final DeviceStatusHistoryRepository statusHistoryRepository;
    private final CareServiceClient careServiceClient;
    private final DeviceServiceClient deviceServiceClient;
    private final long offlineAfterSeconds;
    private final boolean presenceSchedulerEnabled;

    public MonitoringRealtimeService(
            MonitoringRealtimePublisher publisher,
            MonitoringQueryService queryService,
            DeviceLatestStateRepository latestStateRepository,
            DeviceStatusHistoryRepository statusHistoryRepository,
            CareServiceClient careServiceClient,
            DeviceServiceClient deviceServiceClient,
            @Value("${app.monitoring.offline-after-seconds:60}") long offlineAfterSeconds,
            @Value("${app.monitoring.presence-scheduler-enabled:true}") boolean presenceSchedulerEnabled) {
        this.publisher = publisher;
        this.queryService = queryService;
        this.latestStateRepository = latestStateRepository;
        this.statusHistoryRepository = statusHistoryRepository;
        this.careServiceClient = careServiceClient;
        this.deviceServiceClient = deviceServiceClient;
        this.offlineAfterSeconds = offlineAfterSeconds;
        this.presenceSchedulerEnabled = presenceSchedulerEnabled;
    }

    public SseEmitter subscribe(UUID userId, UUID elderlyId) {
        boolean isCaregiver = careServiceClient.getCaregivers(elderlyId).stream()
                .anyMatch(caregiver -> userId.equals(caregiver.userId()));
        if (!isCaregiver) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "No access to this elderly profile");
        }
        return publisher.subscribe(elderlyId, queryService.getElderlyDeviceStates(elderlyId));
    }

    public void publishAfterCommit(UUID deviceId, String sourceEvent, String messageId) {
        Runnable publish = () -> publishDeviceUpdate(deviceId, sourceEvent, messageId);
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    publish.run();
                }
            });
        } else {
            publish.run();
        }
    }

    @Scheduled(fixedDelayString = "${app.monitoring.offline-check-interval-ms:15000}")
    @Transactional
    public void markStaleDevicesOffline() {
        if (!presenceSchedulerEnabled) {
            return;
        }
        Instant now = Instant.now();
        Instant offlineCutoff = now.minusSeconds(offlineAfterSeconds);
        for (DeviceLatestState state : latestStateRepository
                .findByOnlineStatusAndLastSeenAtBefore("ONLINE", offlineCutoff)) {
            state.setOnlineStatus("OFFLINE");
            state.setUpdatedAt(now);
            latestStateRepository.save(state);
            String messageId = "heartbeat-timeout-" + state.getDeviceId() + "-" + now.toEpochMilli();
            statusHistoryRepository.save(DeviceStatusHistory.builder()
                    .deviceId(state.getDeviceId())
                    .status("OFFLINE")
                    .occurredAt(now)
                    .receivedAt(now)
                    .messageId(messageId)
                    .build());
            publishAfterCommit(state.getDeviceId(), "HEARTBEAT_TIMEOUT", messageId);
        }
    }

    private void publishDeviceUpdate(UUID deviceId, String sourceEvent, String messageId) {
        try {
            UUID roomId = deviceServiceClient.getCurrentRoomId(deviceId);
            if (roomId == null) {
                return;
            }
            CareServiceClient.RoomContextDto roomContext = careServiceClient.getRoomContext(roomId);
            if (roomContext == null || roomContext.elderly() == null) {
                return;
            }
            DeviceLatestState state = latestStateRepository.findById(deviceId).orElse(null);
            if (state == null) {
                return;
            }
            DeviceStateResponse response = DeviceStateResponse.from(state);
            if ("ACTIVITY_UPDATE".equals(sourceEvent) && "FALL".equals(state.getActivity())) {
                publisher.publish(roomContext.elderly().id(),
                        new MonitoringUpdate("FALL_ALERT", sourceEvent, response, messageId));
            } else {
                publisher.publish(roomContext.elderly().id(),
                        new MonitoringUpdate("DEVICE_UPDATE", sourceEvent, response, messageId));
            }
        } catch (RuntimeException ex) {
            log.warn("Failed to publish realtime update for deviceId={}: {}", deviceId, ex.getMessage());
        }
    }

    public record MonitoringUpdate(
            String type,
            String sourceEvent,
            DeviceStateResponse state,
            String messageId
    ) {}
}
