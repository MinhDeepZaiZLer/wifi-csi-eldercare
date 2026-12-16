package com.kynn.monitoring_service.controller;

import com.kynn.monitoring_service.dto.response.ActivityEventResponse;
import com.kynn.monitoring_service.dto.response.DeviceStateResponse;
import com.kynn.monitoring_service.dto.response.DeviceStatusHistoryResponse;
import com.kynn.monitoring_service.service.MonitoringQueryService;
import com.kynn.monitoring_service.service.MonitoringRealtimeService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;
import org.springframework.data.domain.Page;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1")
@RequiredArgsConstructor
public class MonitoringController {

    private final MonitoringQueryService queryService;
    private final MonitoringRealtimeService realtimeService;

    @GetMapping("/devices/{id}/state")
    public DeviceStateResponse getDeviceState(@PathVariable UUID id) {
        return queryService.getDeviceState(id);
    }

    @GetMapping("/devices/{id}/status-history")
    public Page<DeviceStatusHistoryResponse> getDeviceStatusHistory(
            @PathVariable UUID id,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return queryService.getDeviceStatusHistory(id, page, size);
    }

    @GetMapping("/elderly/{id}/activities")
    public Page<ActivityEventResponse> getElderlyActivities(
            @PathVariable UUID id,
            @RequestParam(required = false) String activity,
            @RequestParam(required = false) Instant from,
            @RequestParam(required = false) Instant to,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return queryService.getElderlyActivities(id, activity, from, to, page, size);
    }

    @GetMapping("/elderly/{id}/devices/states")
    public List<DeviceStateResponse> getElderlyDeviceStates(@PathVariable UUID id) {
        return queryService.getElderlyDeviceStates(id);
    }

    @GetMapping(value = "/elderly/{id}/monitoring/stream", produces = MediaType.TEXT_EVENT_STREAM_VALUE)
    public SseEmitter streamElderlyUpdates(
            @PathVariable UUID id,
            @RequestHeader("X-User-Id") UUID userId) {
        return realtimeService.subscribe(userId, id);
    }
}
