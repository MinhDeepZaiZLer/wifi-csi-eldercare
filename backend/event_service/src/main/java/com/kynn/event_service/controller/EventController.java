package com.kynn.event_service.controller;

import com.kynn.event_service.dto.request.CreateSosRequest;
import com.kynn.event_service.dto.request.EventActionRequest;
import com.kynn.event_service.dto.response.FallEventDetailResponse;
import com.kynn.event_service.dto.response.FallEventResponse;
import com.kynn.event_service.dto.response.SosEventResponse;
import com.kynn.event_service.service.EventManagementService;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1")
@RequiredArgsConstructor
public class EventController {

    private final EventManagementService eventService;

    @GetMapping("/elderly/{id}/events")
    public Page<FallEventResponse> listEvents(
            @PathVariable UUID id,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return eventService.listFallEvents(id, page, size);
    }

    @GetMapping("/events/{id}")
    public FallEventDetailResponse getEventDetail(@PathVariable UUID id) {
        return eventService.getFallEventDetail(id);
    }

    @PostMapping("/events/{id}/confirm")
    public FallEventResponse confirm(@PathVariable UUID id, @RequestBody(required = false) EventActionRequest request) {
        return eventService.confirmFallEvent(id, request);
    }

    @PostMapping("/events/{id}/false-alarm")
    public FallEventResponse falseAlarm(@PathVariable UUID id, @RequestBody(required = false) EventActionRequest request) {
        return eventService.markFalseAlarm(id, request);
    }

    @PostMapping("/events/{id}/resolve")
    public FallEventResponse resolve(@PathVariable UUID id, @RequestBody(required = false) EventActionRequest request) {
        return eventService.resolveFallEvent(id, request);
    }

    @PostMapping("/elderly/{id}/sos")
    @ResponseStatus(HttpStatus.CREATED)
    public SosEventResponse triggerSos(@PathVariable UUID id, @RequestBody(required = false) CreateSosRequest request) {
        return eventService.createSos(id, request);
    }

    @GetMapping("/elderly/{id}/sos")
    public Page<SosEventResponse> listSos(
            @PathVariable UUID id,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return eventService.listSosEvents(id, page, size);
    }

    @PostMapping("/sos/{id}/resolve")
    public SosEventResponse resolveSos(@PathVariable UUID id) {
        return eventService.resolveSos(id);
    }
}
