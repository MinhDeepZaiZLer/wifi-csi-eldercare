package com.kynn.monitoring_service.service;

import com.kynn.monitoring_service.common.exception.NotFoundException;
import com.kynn.monitoring_service.dto.response.ActivityEventResponse;
import com.kynn.monitoring_service.dto.response.DeviceStateResponse;
import com.kynn.monitoring_service.dto.response.DeviceStatusHistoryResponse;
import com.kynn.monitoring_service.entity.DeviceLatestState;
import com.kynn.monitoring_service.integration.CareServiceClient;
import com.kynn.monitoring_service.integration.DeviceServiceClient;
import com.kynn.monitoring_service.repository.ActivityEventRepository;
import com.kynn.monitoring_service.repository.DeviceLatestStateRepository;
import com.kynn.monitoring_service.repository.DeviceStatusHistoryRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class MonitoringQueryService {

    private final DeviceLatestStateRepository latestStateRepository;
    private final ActivityEventRepository activityEventRepository;
    private final DeviceStatusHistoryRepository statusHistoryRepository;
    private final CareServiceClient careServiceClient;
    private final DeviceServiceClient deviceServiceClient;

    @Transactional(readOnly = true)
    public DeviceStateResponse getDeviceState(UUID deviceId) {
        DeviceLatestState state = latestStateRepository.findById(deviceId)
                .orElseThrow(() -> new NotFoundException("Device state not found for deviceId: " + deviceId));
        return DeviceStateResponse.from(state);
    }

    @Transactional(readOnly = true)
    public Page<DeviceStatusHistoryResponse> getDeviceStatusHistory(UUID deviceId, int page, int size) {
        return statusHistoryRepository
                .findByDeviceIdOrderByOccurredAtDesc(deviceId, PageRequest.of(page, size))
                .map(DeviceStatusHistoryResponse::from);
    }

    @Transactional(readOnly = true)
    public Page<ActivityEventResponse> getElderlyActivities(UUID elderlyId, String activity, Instant from, Instant to, int page, int size) {
        List<UUID> deviceIds = resolveElderlyDeviceIds(elderlyId, "CSI");
        if (deviceIds.isEmpty()) {
            return Page.empty();
        }
        PageRequest pageable = PageRequest.of(page, size);
        if (activity != null && !activity.isBlank()) {
            String normalizedActivity = activity.trim().toUpperCase();
            if (from != null && to != null) {
                return activityEventRepository
                        .findByDeviceIdInAndActivityAndOccurredAtBetweenOrderByOccurredAtDesc(
                                deviceIds, normalizedActivity, from, to, pageable)
                        .map(ActivityEventResponse::from);
            }
            return activityEventRepository
                    .findByDeviceIdInAndActivityOrderByOccurredAtDesc(deviceIds, normalizedActivity, pageable)
                    .map(ActivityEventResponse::from);
        }
        if (from != null && to != null) {
            return activityEventRepository
                    .findByDeviceIdInAndOccurredAtBetweenOrderByOccurredAtDesc(deviceIds, from, to, pageable)
                    .map(ActivityEventResponse::from);
        }
        return activityEventRepository
                .findByDeviceIdInOrderByOccurredAtDesc(deviceIds, pageable)
                .map(ActivityEventResponse::from);
    }

    @Transactional(readOnly = true)
    public List<DeviceStateResponse> getElderlyDeviceStates(UUID elderlyId) {
        List<UUID> deviceIds = resolveElderlyDeviceIds(elderlyId, "CSI");
        if (deviceIds.isEmpty()) {
            return List.of();
        }
        Map<UUID, DeviceLatestState> statesByDeviceId = latestStateRepository.findByDeviceIdIn(deviceIds).stream()
                .collect(Collectors.toMap(DeviceLatestState::getDeviceId, Function.identity()));
        return deviceIds.stream()
                .map(deviceId -> statesByDeviceId.containsKey(deviceId)
                        ? DeviceStateResponse.from(statesByDeviceId.get(deviceId))
                        : new DeviceStateResponse(deviceId, null, "OFFLINE", null, null, null, null))
                .toList();
    }

    private List<UUID> resolveElderlyDeviceIds(UUID elderlyId, String deviceCategory) {
        CareServiceClient.ElderlyContextDto context = careServiceClient.getElderlyContext(elderlyId);
        if (context == null || context.rooms() == null) {
            return List.of();
        }
        return context.rooms().stream()
                .flatMap(room -> deviceServiceClient.getDevicesByRoom(room.id()).stream())
                .filter(device -> deviceCategory.equalsIgnoreCase(
                        device.deviceCategory() == null ? "CSI" : device.deviceCategory()))
                .map(DeviceServiceClient.DeviceDto::id)
                .distinct()
                .toList();
    }
}
