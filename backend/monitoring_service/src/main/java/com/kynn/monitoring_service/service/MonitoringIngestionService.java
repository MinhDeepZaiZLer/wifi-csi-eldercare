package com.kynn.monitoring_service.service;

import com.kynn.monitoring_service.dto.request.ThingsBoardDeviceStatusRequest;
import com.kynn.monitoring_service.dto.request.ThingsBoardTelemetryRequest;
import com.kynn.monitoring_service.dto.response.WebhookAckResponse;
import com.kynn.monitoring_service.entity.ActivityEvent;
import com.kynn.monitoring_service.entity.DeviceLatestState;
import com.kynn.monitoring_service.entity.DeviceStatusHistory;
import com.kynn.monitoring_service.entity.IntegrationMessage;
import com.kynn.monitoring_service.integration.DeviceServiceClient;
import com.kynn.monitoring_service.integration.EventServiceClient;
import com.kynn.monitoring_service.repository.ActivityEventRepository;
import com.kynn.monitoring_service.repository.DeviceLatestStateRepository;
import com.kynn.monitoring_service.repository.DeviceStatusHistoryRepository;
import com.kynn.monitoring_service.repository.IntegrationMessageRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class MonitoringIngestionService {

    private static final Set<String> VALID_ACTIVITIES =
            Set.of("NORMAL", "SITTING", "STANDING", "WALKING", "LYING", "FALL");
    private static final Set<String> VALID_STATUSES = Set.of("ONLINE", "OFFLINE");

    private final DeviceLatestStateRepository latestStateRepository;
    private final ActivityEventRepository activityEventRepository;
    private final DeviceStatusHistoryRepository statusHistoryRepository;
    private final IntegrationMessageRepository integrationMessageRepository;
    private final DeviceServiceClient deviceServiceClient;
    private final EventServiceClient eventServiceClient;
    private final MonitoringRealtimeService realtimeService;

    @Transactional
    public WebhookAckResponse ingestTelemetry(ThingsBoardTelemetryRequest request) {
        Optional<IntegrationMessage> existing = integrationMessageRepository.findByMessageId(request.messageId());
        if (existing.isPresent()) {
            IntegrationMessage msg = existing.get();
            return new WebhookAckResponse(msg.getMessageId(), msg.getDeviceId(), "DUPLICATE", msg.getProcessedAt());
        }

        UUID internalDeviceId = resolveDeviceId(request.deviceId(), request.hardwareId());
        Instant now = Instant.now();
        Instant occurredAt = request.occurredAt() != null ? request.occurredAt() : now;
        String eventType = request.eventType().trim().toUpperCase();

        IntegrationMessage logMsg = IntegrationMessage.builder()
                .messageId(request.messageId())
                .deviceId(internalDeviceId)
                .eventType(eventType)
                .processingStatus("RECEIVED")
                .receivedAt(now)
                .build();

        if (internalDeviceId == null) {
            logMsg.setProcessingStatus("FAILED");
            logMsg.setProcessedAt(now);
            logMsg.setErrorMessage("Device not found for thingsboardDeviceId=" + request.deviceId()
                    + ", hardwareId=" + request.hardwareId());
            integrationMessageRepository.save(logMsg);
            return new WebhookAckResponse(request.messageId(), null, "FAILED", now);
        }

        DeviceLatestState state = latestStateRepository.findById(internalDeviceId)
                .orElseGet(() -> DeviceLatestState.builder().deviceId(internalDeviceId).build());

        if ("HEARTBEAT".equals(eventType)) {
            state.setLastHeartbeatAt(occurredAt);
            state.setLastSeenAt(occurredAt);
            updateOnlineStatus(state, "ONLINE", occurredAt, now, request.messageId());
            state.setUpdatedAt(now);
            latestStateRepository.save(state);
            realtimeService.publishAfterCommit(internalDeviceId, eventType, request.messageId());
        } else if ("ACTIVITY_UPDATE".equals(eventType)) {
            String activity = request.activity() != null ? request.activity().trim().toUpperCase() : "";
            if (!VALID_ACTIVITIES.contains(activity)) {
                logMsg.setProcessingStatus("FAILED");
                logMsg.setProcessedAt(now);
                logMsg.setErrorMessage("Invalid activity: " + request.activity());
                integrationMessageRepository.save(logMsg);
                throw new IllegalArgumentException("Invalid activity: " + request.activity());
            }

            state.setActivity(activity);
            state.setLastActivityAt(occurredAt);
            state.setLastSeenAt(occurredAt);
            updateOnlineStatus(state, "ONLINE", occurredAt, now, request.messageId());
            state.setUpdatedAt(now);
            latestStateRepository.save(state);
            realtimeService.publishAfterCommit(internalDeviceId, eventType, request.messageId());

            if (!activityEventRepository.existsByMessageId(request.messageId())) {
                activityEventRepository.save(ActivityEvent.builder()
                        .deviceId(internalDeviceId)
                        .activity(activity)
                        .occurredAt(occurredAt)
                        .receivedAt(now)
                        .messageId(request.messageId())
                        .build());
            }

            if ("FALL".equals(activity)) {
                eventServiceClient.publishFallSignal(internalDeviceId, occurredAt, request.messageId());
            }
        } else {
            logMsg.setProcessingStatus("FAILED");
            logMsg.setProcessedAt(now);
            logMsg.setErrorMessage("Unsupported eventType: " + eventType);
            integrationMessageRepository.save(logMsg);
            throw new IllegalArgumentException("Unsupported eventType: " + eventType);
        }

        logMsg.setProcessingStatus("PROCESSED");
        logMsg.setProcessedAt(now);
        integrationMessageRepository.save(logMsg);
        return new WebhookAckResponse(request.messageId(), internalDeviceId, "PROCESSED", now);
    }

    @Transactional
    public WebhookAckResponse ingestDeviceStatus(ThingsBoardDeviceStatusRequest request) {
        Optional<IntegrationMessage> existing = integrationMessageRepository.findByMessageId(request.messageId());
        if (existing.isPresent()) {
            IntegrationMessage msg = existing.get();
            return new WebhookAckResponse(msg.getMessageId(), msg.getDeviceId(), "DUPLICATE", msg.getProcessedAt());
        }

        UUID internalDeviceId = resolveDeviceId(request.deviceId());
        Instant now = Instant.now();
        Instant occurredAt = request.occurredAt() != null ? request.occurredAt() : now;
        String status = request.status().trim().toUpperCase();
        if (!"DEVICE_STATUS".equalsIgnoreCase(request.eventType().trim())) {
            throw new IllegalArgumentException("Unsupported eventType: " + request.eventType());
        }

        IntegrationMessage logMsg = IntegrationMessage.builder()
                .messageId(request.messageId())
                .deviceId(internalDeviceId)
                .eventType("DEVICE_STATUS")
                .processingStatus("RECEIVED")
                .receivedAt(now)
                .build();

        if (!VALID_STATUSES.contains(status)) {
            logMsg.setProcessingStatus("FAILED");
            logMsg.setProcessedAt(now);
            logMsg.setErrorMessage("Invalid device status: " + request.status());
            integrationMessageRepository.save(logMsg);
            throw new IllegalArgumentException("Invalid device status: " + request.status());
        }

        if (internalDeviceId == null) {
            logMsg.setProcessingStatus("FAILED");
            logMsg.setProcessedAt(now);
            logMsg.setErrorMessage("Device not found for thingsboardDeviceId=" + request.deviceId());
            integrationMessageRepository.save(logMsg);
            return new WebhookAckResponse(request.messageId(), null, "FAILED", now);
        }

        DeviceLatestState state = latestStateRepository.findById(internalDeviceId)
                .orElseGet(() -> DeviceLatestState.builder().deviceId(internalDeviceId).build());

        boolean statusChanged = updateOnlineStatus(state, status, occurredAt, now, request.messageId());
        if ("ONLINE".equals(status)) {
            state.setLastSeenAt(occurredAt);
        }
        state.setUpdatedAt(now);
        latestStateRepository.save(state);

        if (statusChanged) {
            realtimeService.publishAfterCommit(internalDeviceId, "DEVICE_STATUS", request.messageId());
        }

        logMsg.setProcessingStatus("PROCESSED");
        logMsg.setProcessedAt(now);
        integrationMessageRepository.save(logMsg);
        return new WebhookAckResponse(request.messageId(), internalDeviceId, "PROCESSED", now);
    }

    private UUID resolveDeviceId(UUID thingsboardDeviceId) {
        if (thingsboardDeviceId == null) {
            return null;
        }
        DeviceServiceClient.DeviceDto device = deviceServiceClient.getByThingsboardId(thingsboardDeviceId);
        return device != null ? device.id() : null;
    }

    private UUID resolveDeviceId(UUID thingsboardDeviceId, String hardwareId) {
        if (thingsboardDeviceId != null) {
            return resolveDeviceId(thingsboardDeviceId);
        }
        if (hardwareId == null || hardwareId.isBlank()) {
            return null;
        }
        DeviceServiceClient.DeviceDto device = deviceServiceClient.getByHardwareId(hardwareId.trim());
        return device != null ? device.id() : null;
    }

    private boolean updateOnlineStatus(
            DeviceLatestState state,
            String status,
            Instant occurredAt,
            Instant receivedAt,
            String messageId) {
        boolean statusChanged = !status.equals(state.getOnlineStatus());
        state.setOnlineStatus(status);
        if (statusChanged) {
            statusHistoryRepository.save(DeviceStatusHistory.builder()
                    .deviceId(state.getDeviceId())
                    .status(status)
                    .occurredAt(occurredAt)
                    .receivedAt(receivedAt)
                    .messageId(messageId)
                    .build());
        }
        return statusChanged;
    }
}
