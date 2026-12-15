package com.kynn.notification_service.controller;

import com.kynn.notification_service.dto.request.SendNotificationRequest;
import com.kynn.notification_service.dto.response.NotificationResponse;
import com.kynn.notification_service.service.NotificationService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/internal/notifications")
@RequiredArgsConstructor
public class InternalNotificationController {

    private final NotificationService notificationService;

    @PostMapping("/send")
    @ResponseStatus(HttpStatus.CREATED)
    public List<NotificationResponse> send(@Valid @RequestBody SendNotificationRequest request) {
        return notificationService.sendBatch(request);
    }
}
