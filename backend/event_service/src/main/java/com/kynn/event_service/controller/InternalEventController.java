package com.kynn.event_service.controller;

import com.kynn.event_service.dto.request.FallSignalRequest;
import com.kynn.event_service.dto.response.FallEventResponse;
import com.kynn.event_service.service.EventManagementService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/internal/events")
@RequiredArgsConstructor
public class InternalEventController {

    private final EventManagementService eventService;

    @PostMapping("/fall-signals")
    @ResponseStatus(HttpStatus.CREATED)
    public FallEventResponse receiveFallSignal(@Valid @RequestBody FallSignalRequest request) {
        return eventService.handleFallSignal(request);
    }
}
