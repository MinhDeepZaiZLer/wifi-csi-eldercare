package com.kynn.notification_service.controller;

import com.kynn.notification_service.dto.request.RegisterDeviceTokenRequest;
import com.kynn.notification_service.dto.response.NotificationResponse;
import com.kynn.notification_service.dto.response.UserDeviceResponse;
import com.kynn.notification_service.service.NotificationService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/notifications")
@RequiredArgsConstructor
public class NotificationController {

    private final NotificationService notificationService;

    @PostMapping("/tokens")
    @ResponseStatus(HttpStatus.CREATED)
    public UserDeviceResponse registerToken(@Valid @RequestBody RegisterDeviceTokenRequest request) {
        return notificationService.registerToken(request);
    }

    @DeleteMapping("/tokens")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void unregisterToken(@RequestParam String fcmToken) {
        notificationService.unregisterToken(fcmToken);
    }

    @GetMapping
    public Page<NotificationResponse> listMyNotifications(
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return notificationService.listMyNotifications(page, size);
    }

    @PatchMapping("/{id}/read")
    public NotificationResponse markAsReadPatch(@PathVariable UUID id) {
        return notificationService.markAsRead(id);
    }

    @PostMapping("/{id}/read")
    public NotificationResponse markAsReadPost(@PathVariable UUID id) {
        return notificationService.markAsRead(id);
    }
}
