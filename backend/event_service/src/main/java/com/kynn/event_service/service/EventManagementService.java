package com.kynn.event_service.service;

import com.kynn.event_service.common.UserContext;
import com.kynn.event_service.common.exception.ConflictException;
import com.kynn.event_service.common.exception.NotFoundException;
import com.kynn.event_service.dto.request.CreateSosRequest;
import com.kynn.event_service.dto.request.EventActionRequest;
import com.kynn.event_service.dto.request.FallSignalRequest;
import com.kynn.event_service.dto.response.FallEventDetailResponse;
import com.kynn.event_service.dto.response.FallEventResponse;
import com.kynn.event_service.dto.response.SosEventResponse;
import com.kynn.event_service.entity.EventAssignment;
import com.kynn.event_service.entity.FallEvent;
import com.kynn.event_service.entity.FallEventTransition;
import com.kynn.event_service.entity.SosEvent;
import com.kynn.event_service.integration.CareServiceClient;
import com.kynn.event_service.integration.DeviceServiceClient;
import com.kynn.event_service.integration.NotificationServiceClient;
import com.kynn.event_service.repository.EventAssignmentRepository;
import com.kynn.event_service.repository.FallEventRepository;
import com.kynn.event_service.repository.FallEventTransitionRepository;
import com.kynn.event_service.repository.SosEventRepository;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Service
public class EventManagementService {

    private final FallEventRepository fallEventRepository;
    private final FallEventTransitionRepository transitionRepository;
    private final SosEventRepository sosEventRepository;
    private final EventAssignmentRepository assignmentRepository;
    private final DeviceServiceClient deviceServiceClient;
    private final CareServiceClient careServiceClient;
    private final NotificationServiceClient notificationServiceClient;
    private final long fallDedupSeconds;

    public EventManagementService(
            FallEventRepository fallEventRepository,
            FallEventTransitionRepository transitionRepository,
            SosEventRepository sosEventRepository,
            EventAssignmentRepository assignmentRepository,
            DeviceServiceClient deviceServiceClient,
            CareServiceClient careServiceClient,
            NotificationServiceClient notificationServiceClient,
            @Value("${app.event.fall-dedup-seconds:120}") long fallDedupSeconds) {
        this.fallEventRepository = fallEventRepository;
        this.transitionRepository = transitionRepository;
        this.sosEventRepository = sosEventRepository;
        this.assignmentRepository = assignmentRepository;
        this.deviceServiceClient = deviceServiceClient;
        this.careServiceClient = careServiceClient;
        this.notificationServiceClient = notificationServiceClient;
        this.fallDedupSeconds = fallDedupSeconds;
    }

    @Transactional
    public FallEventResponse handleFallSignal(FallSignalRequest request) {
        UUID roomId = deviceServiceClient.getCurrentRoomId(request.deviceId());
        if (roomId == null) {
            throw new NotFoundException("Device is not assigned to any room: " + request.deviceId());
        }
        CareServiceClient.RoomContextDto ctx = careServiceClient.getRoomContext(roomId);
        if (ctx == null || ctx.elderly() == null) {
            throw new NotFoundException("Room context / elderly not found for roomId: " + roomId);
        }

        UUID elderlyId = ctx.elderly().id();
        Instant detectedAt = request.detectedAt() != null ? request.detectedAt() : Instant.now();
        Instant dedupWindowStart = detectedAt.minusSeconds(fallDedupSeconds);

        Optional<FallEvent> openEvent = fallEventRepository
                .findFirstByElderlyIdAndStatusInAndDetectedAtAfterOrderByDetectedAtDesc(
                        elderlyId, List.of("PENDING_CONFIRMATION", "CONFIRMED"), dedupWindowStart);
        if (openEvent.isPresent()) {
            return FallEventResponse.from(openEvent.get());
        }

        FallEvent event = fallEventRepository.save(FallEvent.builder()
                .elderlyId(elderlyId)
                .roomId(roomId)
                .deviceId(request.deviceId())
                .detectedAt(detectedAt)
                .status("PENDING_CONFIRMATION")
                .severity("HIGH")
                .build());

        transitionRepository.save(FallEventTransition.builder()
                .fallEventId(event.getId())
                .fromStatus(null)
                .toStatus("PENDING_CONFIRMATION")
                .note("Detected at room " + (ctx.room() != null ? ctx.room().name() : roomId))
                .build());

        List<UUID> caregiverIds = assignAndNotify(
                elderlyId,
                event.getId(),
                "Cảnh báo té ngã tiềm ẩn",
                "Phát hiện dấu hiệu té ngã tại phòng "
                        + (ctx.room() != null ? ctx.room().name() : "")
                        + " (" + ctx.elderly().fullName() + "). Vui lòng kiểm tra và xác nhận.",
                "FALL_ALERT");

        return FallEventResponse.from(event);
    }

    @Transactional(readOnly = true)
    public Page<FallEventResponse> listFallEvents(UUID elderlyId, int page, int size) {
        return fallEventRepository
                .findByElderlyIdOrderByDetectedAtDesc(elderlyId, PageRequest.of(page, size))
                .map(FallEventResponse::from);
    }

    @Transactional(readOnly = true)
    public FallEventDetailResponse getFallEventDetail(UUID eventId) {
        FallEvent event = getFallEventOrThrow(eventId);
        List<FallEventDetailResponse.TransitionDto> transitions = transitionRepository
                .findByFallEventIdOrderByChangedAtAsc(eventId).stream()
                .map(FallEventDetailResponse.TransitionDto::from)
                .toList();
        return new FallEventDetailResponse(FallEventResponse.from(event), transitions);
    }

    @Transactional
    public FallEventResponse confirmFallEvent(UUID eventId, EventActionRequest request) {
        FallEvent event = getFallEventOrThrow(eventId);
        if (!"PENDING_CONFIRMATION".equals(event.getStatus())) {
            throw new ConflictException("Only PENDING_CONFIRMATION events can be confirmed");
        }
        String from = event.getStatus();
        event.setStatus("CONFIRMED");
        event.setConfirmedAt(Instant.now());
        event = fallEventRepository.save(event);
        recordTransition(eventId, from, "CONFIRMED", request);
        return FallEventResponse.from(event);
    }

    @Transactional
    public FallEventResponse markFalseAlarm(UUID eventId, EventActionRequest request) {
        FallEvent event = getFallEventOrThrow(eventId);
        if (!"PENDING_CONFIRMATION".equals(event.getStatus())) {
            throw new ConflictException("Only PENDING_CONFIRMATION events can be marked as FALSE_ALARM");
        }
        String from = event.getStatus();
        event.setStatus("FALSE_ALARM");
        event.setResolvedAt(Instant.now());
        event = fallEventRepository.save(event);
        recordTransition(eventId, from, "FALSE_ALARM", request);
        return FallEventResponse.from(event);
    }

    @Transactional
    public FallEventResponse resolveFallEvent(UUID eventId, EventActionRequest request) {
        FallEvent event = getFallEventOrThrow(eventId);
        if (!"CONFIRMED".equals(event.getStatus())) {
            throw new ConflictException("Only CONFIRMED events can be resolved");
        }
        String from = event.getStatus();
        event.setStatus("RESOLVED");
        event.setResolvedAt(Instant.now());
        event = fallEventRepository.save(event);
        recordTransition(eventId, from, "RESOLVED", request);
        return FallEventResponse.from(event);
    }

    @Transactional
    public SosEventResponse createSos(UUID elderlyId, CreateSosRequest request) {
        SosEvent sos = sosEventRepository.save(SosEvent.builder()
                .elderlyId(elderlyId)
                .deviceId(request != null ? request.deviceId() : null)
                .triggeredAt(Instant.now())
                .status("PENDING_CONFIRMATION")
                .build());

        assignAndNotify(
                elderlyId,
                sos.getId(),
                "Cảnh báo SOS khẩn cấp",
                "Người cao tuổi vừa kích hoạt tín hiệu SOS khẩn cấp. Vui lòng kiểm tra ngay.",
                "SOS_ALERT");

        return SosEventResponse.from(sos);
    }

    @Transactional(readOnly = true)
    public Page<SosEventResponse> listSosEvents(UUID elderlyId, int page, int size) {
        return sosEventRepository
                .findByElderlyIdOrderByTriggeredAtDesc(elderlyId, PageRequest.of(page, size))
                .map(SosEventResponse::from);
    }

    @Transactional
    public SosEventResponse resolveSos(UUID sosId) {
        SosEvent sos = sosEventRepository.findById(sosId)
                .orElseThrow(() -> new NotFoundException("SOS event not found: " + sosId));
        sos.setStatus("RESOLVED");
        sos.setResolvedAt(Instant.now());
        return SosEventResponse.from(sosEventRepository.save(sos));
    }

    private FallEvent getFallEventOrThrow(UUID eventId) {
        return fallEventRepository.findById(eventId)
                .orElseThrow(() -> new NotFoundException("Fall event not found: " + eventId));
    }

    private void recordTransition(UUID eventId, String from, String to, EventActionRequest request) {
        transitionRepository.save(FallEventTransition.builder()
                .fallEventId(eventId)
                .fromStatus(from)
                .toStatus(to)
                .changedBy(UserContext.currentUserId())
                .note(request != null ? request.note() : null)
                .build());
    }

    private List<UUID> assignAndNotify(UUID elderlyId, UUID eventId, String title, String body, String type) {
        List<UUID> caregiverIds = careServiceClient.getCaregivers(elderlyId).stream()
                .map(CareServiceClient.CaregiverInfoDto::userId)
                .distinct()
                .toList();

        for (UUID caregiverId : caregiverIds) {
            assignmentRepository.save(EventAssignment.builder()
                    .eventId(eventId)
                    .caregiverUserId(caregiverId)
                    .responseStatus("NOTIFIED")
                    .build());
        }
        notificationServiceClient.sendAlert(caregiverIds, eventId, title, body, type);
        return caregiverIds;
    }
}
